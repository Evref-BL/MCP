"
Runs Renraku critique rules over a requested image scope and returns paginated critique hits grouped by rule class.
"
Class {
	#name : 'MCPToolRunCritiques',
	#superclass : 'MCPToolSearch',
	#traits : 'TMCPMethodTool',
	#classTraits : 'TMCPMethodTool classTrait',
	#instVars : [
		'lastHits'
	],
	#category : 'MCP-IDE-Tools',
	#package : 'MCP-IDE',
	#tag : 'Tools'
}

{ #category : 'metadata' }
MCPToolRunCritiques class >> groupName [

	^ self methodsGroupName
]

{ #category : 'metadata' }
MCPToolRunCritiques class >> toolName [

	^ 'critique_run'
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> addIntervalFromAnchor: sourceAnchor of: target flaggedBy: aRuleClassName toHitData: data [
	"A hit in a method also says the line of the method as stored where it is and the code there, as a compile's critiques do; the interval stays for a tool that reads offsets."

	| interval |
	interval := (self sourceIntervalOf: sourceAnchor) ifNil: [ ^ self ].
	data at: #interval put: (String streamContents: [ :stream | stream << interval first asString << '-' << interval last asString ]).
	(target isNotNil and: [ target isCompiledMethod ]) ifFalse: [ ^ self ].
	self
		addLineAndCodeAt: interval
		flaggedBy: aRuleClassName
		in: target sourceCode
		to: data
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> addTarget: target toHitData: data [

	target ifNil: [ ^ self ].
	target isCompiledMethod ifTrue: [
			data at: #method put: (self methodReferenceForCompiledMethod: target).
			^ self ].
	target isBehavior ifTrue: [
			data at: #class put: (self targetNameForBehavior: target).
			^ self ].
	target class name = #Package ifTrue: [
			data at: #package put: target name.
			^ self ].
	data at: #entity put: target printString
]

{ #category : 'metadata' }
MCPToolRunCritiques >> additionalKeywords [

	^ #( 'critique' 'critiques' 'lint' 'renraku' 'rule' 'rules' 'quality' 'review' )
]

{ #category : 'private - rules' }
MCPToolRunCritiques >> allRuleClasses [
	"Every rule Renraku knows. Which of them run on an entity is decided there, since a manifest may force one the image has off."

	^ ReRuleManager visibleRuleClasses asArray sort: [ :left :right | left name <= right name ]
]

{ #category : 'metadata' }
MCPToolRunCritiques >> buildInputSchema [

	^ MCPStructureInputSchema
		  properties: {
				  self methodSearchScopeSchemaProperty.
				  self ruleClassesSchemaProperty.
				  self offsetInputProperty }
		  required: #(  )
]

{ #category : 'private - results' }
MCPToolRunCritiques >> contentTextForStructuredContent: structuredContent [
	"Each rule reads as one line naming it, then its hits two spaces in, one line each."

	| data rest |
	data := structuredContent at: #data ifAbsent: [ ^ super contentTextForStructuredContent: structuredContent ].
	^ String streamContents: [ :stream |
			  self summaryAndWarningsOn: stream for: structuredContent.
			  rest := data copy.
			  rest removeKey: #rules ifAbsent: [ nil ].
			  rest removeKey: #hitsByRule ifAbsent: [ nil ].
			  self dataTextOn: stream for: rest.
			  data at: #hitsByRule ifPresent: [ :counts | self hitsByRuleTextOn: stream for: counts ].
			  (data at: #rules ifAbsent: [ #(  ) ]) do: [ :group |
					  self ruleTextOn: stream for: group.
					  (group at: #hits) do: [ :hit | self hitTextOn: stream for: hit ] ] ]
]

{ #category : 'private - results' }
MCPToolRunCritiques >> countTextForRequest: request page: page [
	"7 critique hits, 100 of 156 critique hits, Critique hits 101 to 156 of 156, No critique hits from offset 160. A run that stopped one hit past the page counted no total, so none is stated: First 20 critique hits, Critique hits 21 to 40."

	| offset returned |
	offset := request integerArgumentOrDefaultNamed: 'offset'.
	returned := page returnedCount.
	returned = 0 ifTrue: [
			^ 'No critique hits' , (offset > 0
				   ifTrue: [ ' from offset ' , offset printString ]
				   ifFalse: [ '' ]) ].
	^ String streamContents: [ :stream |
			  offset = 0
				  ifTrue: [ self firstPageCountOn: stream page: page ]
				  ifFalse: [
						  stream << (returned = 1
							   ifTrue: [ 'Critique hit ' ]
							   ifFalse: [ 'Critique hits ' ]).
						  stream print: offset + 1.
						  returned = 1 ifFalse: [
								  stream << ' to '.
								  stream print: offset + returned ].
						  page countsByKind ifNotNil: [
								  stream << ' of '.
								  stream print: page totalCount ] ] ]
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> critiqueEntryFor: critique rule: rule fallbackEntity: fallbackEntity [
	"The rule class and its title say which rule this is; its rationale is documentation of the rule,
	not of the hit, and is the same on every one of them. Only advertise a rewrite that compilation also recommends."

	| entry |
	entry := Dictionary new.
	entry at: #ruleClass put: rule class name asString.
	entry at: #title put: rule name asString.
	rule severity ifNotNil: [ :severity | entry at: #severity put: severity asString ].
	(MCPToolMethodMutation new canRecommendRewriteOf: rule) ifTrue: [ entry at: #fixable put: true ].
	entry at: #hit put: (self hitDataForCritique: critique rule: rule fallbackEntity: fallbackEntity).
	^ entry
]

{ #category : 'private - running' }
MCPToolRunCritiques >> critiquesOfRule: aRule on: entities runsOn: runsOnBlock do: aBlock [
	"Each critique aRule makes on each of entities it runs on, with the rule and the entity it was checking."

	entities do: [ :each |
			(runsOnBlock value: aRule value: each) ifTrue: [
				aRule check: each forCritiquesDo: [ :critique | aBlock value: critique value: aRule value: each ] ] ]
]

{ #category : 'private - rules' }
MCPToolRunCritiques >> critiquesOfRuleClass: ruleClass in: aCritiqueScope runsOn: runsOnBlock do: aBlock [
	"Each critique the rule makes in aCritiqueScope, with the rule and the entity it was checking, on every kind of entity the rule checks."

	ruleClass checksMethod ifTrue: [
			self
				critiquesOfRule: ruleClass new
				on: aCritiqueScope methods
				runsOn: runsOnBlock
				do: aBlock ].
	ruleClass checksNode ifTrue: [
			self
				nodeCritiquesOfRuleClass: ruleClass
				in: aCritiqueScope
				runsOn: runsOnBlock
				do: aBlock ].
	ruleClass checksClass ifTrue: [
			self
				critiquesOfRule: ruleClass new
				on: aCritiqueScope behaviors
				runsOn: runsOnBlock
				do: aBlock ].
	ruleClass checksPackage ifTrue: [
			self
				critiquesOfRule: ruleClass new
				on: aCritiqueScope packages
				runsOn: runsOnBlock
				do: aBlock ]
]

{ #category : 'metadata' }
MCPToolRunCritiques >> defaultExposure [

	^ 'static'
]

{ #category : 'metadata' }
MCPToolRunCritiques >> defaultPageLimit [
	"Every page is another call, so a page holds what most packages have. One of a run that is not counted is shorter: see uncountedPageLimit."

	^ 100
]

{ #category : 'metadata' }
MCPToolRunCritiques >> description [

	^ 'Run Renraku critique rules over a scoped part of the Pharo image and return paginated hits grouped by rule. A rule method_rewrite can apply says so.'
]

{ #category : 'private - results' }
MCPToolRunCritiques >> filtersRequest: request [
	"Rules choose what is run, not which hits are kept."

	^ false
]

{ #category : 'private - results' }
MCPToolRunCritiques >> finalizedRuleGroup: group [

	| finalized |
	finalized := group copy.
	finalized at: #hits put: (group at: #hits) asArray.
	^ finalized
]

{ #category : 'private - results' }
MCPToolRunCritiques >> firstPageCountOn: stream page: page [

	page nextOffset ifNil: [ ^ stream << (self textForCount: page returnedCount noun: self searchedNoun) ].
	page countsByKind ifNil: [ ^ stream << 'First ' << (self textForCount: page returnedCount noun: self searchedNoun) ].
	stream
		print: page returnedCount;
		nextPutAll: ' of ';
		nextPutAll: (self textForCount: page totalCount noun: self searchedNoun)
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> hasCanonicalTargetDataFor: target [

	target ifNil: [ ^ false ].
	target isCompiledMethod ifTrue: [ ^ true ].
	target isBehavior ifTrue: [ ^ true ].
	^ target class name = #Package
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> hitDataForCritique: critique rule: rule fallbackEntity: fallbackEntity [

	| anchor data target |
	data := Dictionary new.
	anchor := self sourceAnchorForCritique: critique.
	target := anchor
		          ifNil: [ fallbackEntity ]
		          ifNotNil: [ :sourceAnchor | self targetEntityFromAnchor: sourceAnchor fallbackEntity: fallbackEntity ].
	self addTarget: target toHitData: data.
	self
		addIntervalFromAnchor: anchor
		of: target
		flaggedBy: rule class name
		toHitData: data.
	^ data
]

{ #category : 'private - results' }
MCPToolRunCritiques >> hitTextOn: stream for: hit [
	"A method, with the line of its stored source where the hit starts and the code there; a class by its name; a package as package Zoo-Animals; anything else as it prints."

	stream
		nextPut: Character lf;
		nextPutAll: '  '.
	hit at: #method ifPresent: [ :method |
			stream nextPutAll: method.
			hit at: #line ifPresent: [ :line |
					stream
						nextPutAll: ' line ';
						print: line ].
			hit at: #code ifPresent: [ :code |
					stream
						nextPutAll: ': ';
						nextPutAll: code ].
			^ self ].
	hit at: #class ifPresent: [ :className | ^ stream nextPutAll: className ].
	hit at: #package ifPresent: [ :packageName |
			^ stream
				  nextPutAll: 'package ';
				  nextPutAll: packageName ].
	stream nextPutAll: (hit at: #entity ifAbsent: [ '' ])
]

{ #category : 'private - results' }
MCPToolRunCritiques >> hitsByRuleTextOn: stream for: countsByRule [
	"Hits by rule: ReAssignmentInBlockRule 2, ReLongMethodsRule 14: in the order the pages list them."

	stream
		nextPut: Character lf;
		nextPutAll: 'Hits by rule: '.
	countsByRule keys sorted
		do: [ :each |
				stream
					nextPutAll: each;
					space;
					print: (countsByRule at: each) ]
		separatedBy: [ stream nextPutAll: ', ' ]
]

{ #category : 'private - methods' }
MCPToolRunCritiques >> methodReferenceForCompiledMethod: aCompiledMethod [

	^ self methodReferenceForBehavior: aCompiledMethod methodClass selector: aCompiledMethod selector
]

{ #category : 'private - results' }
MCPToolRunCritiques >> nextPageTextForOffset: anOffset [
	"Where the next page starts; critique_run takes no filter to narrow its hits with."

	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: 'Next page: offset ';
				  print: anOffset;
				  nextPut: $. ]
]

{ #category : 'private - running' }
MCPToolRunCritiques >> nodeCritiquesOfRuleClass: ruleClass in: aCritiqueScope runsOn: runsOnBlock do: aBlock [
	"A node rule is asked whether it wants the method before its nodes are walked, which is what Renraku's own sweeps do. A rule that excludes a method, as ReDoNotSendSuperInitializeInClassSideRule excludes every instance-side initialize, would otherwise be reported here and by no other tool. The tree gets its nodes back after each critique, since the rules that follow walk it too."

	| rule |
	rule := ruleClass new.
	aCritiqueScope methods do: [ :eachMethod |
			((runsOnBlock value: rule value: eachMethod) and: [ rule shouldCheckMethod: eachMethod ]) ifTrue: [
					| tree |
					tree := aCritiqueScope treeOf: eachMethod.
					tree nodesDo: [ :eachNode |
							rule
								check: eachNode
								forCritiquesDo: [ :critique |
								[ aBlock value: critique value: rule value: eachMethod ] ensure: [ aCritiqueScope giveBackNodesOf: tree ] ] ] ] ]
]

{ #category : 'private - template' }
MCPToolRunCritiques >> queryEntriesForRequest: request scopeQuery: scopeQuery [
	"The hits of the request. A first page always runs the rules. A later page is read from the hits the last run kept, as long as they are what the rules would find now; its scope is still resolved, for the warnings on it. The hits are kept before the rules run, so that a change to code during the run outdates them too."

	| criteria hits offset |
	offset := request integerArgumentOrDefaultNamed: 'offset'.
	criteria := scopeQuery asDictionary -> (request uniqueStringCollectionArgumentNamed: 'ruleClasses').
	(offset > 0 and: [ lastHits isNotNil and: [ lastHits answers: criteria ] ]) ifTrue: [
			scopeQuery behaviors.
			^ lastHits ].
	lastHits := nil.
	hits := MCPCritiqueHits new.
	hits keepFor: criteria.
	self runRulesForRequest: request scope: (MCPCritiqueScope on: scopeQuery) into: hits.
	hits holdsEveryHit ifTrue: [ lastHits := hits ].
	^ hits
]

{ #category : 'private - pagination' }
MCPToolRunCritiques >> queryPageForEntries: hits limit: limit offset: offset [

	hits holdsEveryHit ifFalse: [ ^ super queryPageForEntries: hits entries limit: self uncountedPageLimit offset: offset ].
	^ (super queryPageForEntries: hits entries limit: limit offset: offset)
		  countsByKind: hits countsByRule;
		  yourself
]

{ #category : 'private - template' }
MCPToolRunCritiques >> queryResultDataForPage: page [
	"The first of several pages also counts the hits of each rule, when the run went to its end. An answer of one page lists them all."

	| data |
	data := Dictionary new.
	data at: #rules put: (self ruleGroupsFromEntries: page entries).
	page nextOffset ifNotNil: [ :offset |
			data at: #nextOffset put: offset.
			(page countsByKind isNotNil and: [ offset = page returnedCount ]) ifTrue: [ data at: #hitsByRule put: page countsByKind ] ].
	^ data
]

{ #category : 'private - results' }
MCPToolRunCritiques >> readingNoteForPage: page [
	"A hit in a method names a line of the method as stored, which is not the source a caller compiled."

	^ (page entries anySatisfy: [ :entry | (entry at: #hit) includesKey: #line ]) ifTrue: [
		  'Line numbers count each method as stored; method_get shows it.' ]
]

{ #category : 'private - rules' }
MCPToolRunCritiques >> rule: aRule runsOn: anEntity namedByCaller: aBoolean manifestRules: manifestRulesByPackage [
	"Whether a person's configuration lets aRule run on anEntity: the caller named it, the image has it on or the package's manifest forces it, and the manifest neither marks it a false positive there nor rejects it. Looking a package's manifest up walks its classes, so each package's is looked up once per call, in manifestRulesByPackage."

	| manifestRules |
	manifestRules := manifestRulesByPackage at: anEntity package ifAbsentPut: [ MCPManifestRules for: anEntity ].
	(manifestRules excludes: aRule on: anEntity) ifTrue: [ ^ false ].
	^ aBoolean or: [ aRule class enabled or: [ manifestRules forces: aRule class ] ]
]

{ #category : 'private - rules' }
MCPToolRunCritiques >> ruleClassNamed: aRuleClassName [
	"A rule named in ruleClasses: a misspelt one suggests the rules critique_run runs, and a class that runs no critique is refused as not a rule."

	^ MCPImageLookup classNamed: aRuleClassName role: #critiqueRule details: #(  )
]

{ #category : 'private - rules' }
MCPToolRunCritiques >> ruleClassesFromRequest: request [

	| ruleClassNames |
	ruleClassNames := request uniqueStringCollectionArgumentNamed: 'ruleClasses'.
	ruleClassNames ifEmpty: [ ^ self allRuleClasses ].
	^ (ruleClassNames collect: [ :eachName | self ruleClassNamed: eachName ]) sort: [ :left :right | left name <= right name ]
]

{ #category : 'private - schema' }
MCPToolRunCritiques >> ruleClassesSchemaProperty [

	^ self
		  stringArraySchemaNamed: 'ruleClasses'
		  description: 'Renraku rule class names to run, even if the image has them off. Omitted or empty, the rules Renraku would run.'
		  itemDescription: 'Rule class name.'
]

{ #category : 'private - results' }
MCPToolRunCritiques >> ruleGroupFromEntry: entry [

	| group |
	group := Dictionary new.
	group at: #ruleClass put: (entry at: #ruleClass).
	group at: #title put: (entry at: #title).
	entry at: #severity ifPresent: [ :severity | severity isEmpty ifFalse: [ group at: #severity put: severity ] ].
	entry at: #fixable ifPresent: [ :fixable | group at: #fixable put: fixable ].
	group at: #hits put: OrderedCollection new.
	^ group
]

{ #category : 'private - results' }
MCPToolRunCritiques >> ruleGroupsFromEntries: entries [

	| groups |
	groups := OrderedCollection new.
	entries do: [ :entry |
			| group |
			group := groups detect: [ :eachGroup | (eachGroup at: #ruleClass) = (entry at: #ruleClass) ] ifNone: [
					         | newGroup |
					         newGroup := self ruleGroupFromEntry: entry.
					         groups add: newGroup.
					         newGroup ].
			(group at: #hits) add: (entry at: #hit) ].
	^ groups collect: [ :each | self finalizedRuleGroup: each ] as: Array
]

{ #category : 'private - results' }
MCPToolRunCritiques >> ruleTextOn: stream for: group [
	"MCPStringConcatenationRule: Build strings with a stream. method_rewrite can apply it. Every rule is named by its class, since ruleClasses is how a caller picks rules, and an error says so."

	| title |
	title := group at: #title.
	stream
		nextPut: Character lf;
		nextPutAll: (group at: #ruleClass).
	(group at: #severity ifAbsent: [ nil ]) = 'error' ifTrue: [ stream nextPutAll: ' (error)' ].
	stream nextPutAll: ': '.
	(group at: #fixable ifAbsent: [ false ]) ifFalse: [ ^ stream nextPutAll: title ].
	stream
		nextPutAll: (self textWithoutFinalPeriod: title);
		nextPutAll: '. method_rewrite can apply it.'
]

{ #category : 'private - running' }
MCPToolRunCritiques >> runRulesForRequest: request scope: critiqueScope into: hits [
	"MCP's own rules answer only an agent, which this is. A scope that is not counted is left one hit past the page, so whether another page follows is known without running every rule. Rules the caller names run though the image has them off."

	| manifestRules namedByCaller ruleClasses runsOn |
	ruleClasses := self ruleClassesFromRequest: request.
	namedByCaller := (request uniqueStringCollectionArgumentNamed: 'ruleClasses') isNotEmpty.
	manifestRules := IdentityDictionary new.
	runsOn := [ :rule :entity |
		          self
			          rule: rule
			          runsOn: entity
			          namedByCaller: namedByCaller
			          manifestRules: manifestRules ].
	critiqueScope isCountable ifFalse: [
		hits stopAt: (request integerArgumentOrDefaultNamed: 'offset') + self uncountedPageLimit + 1 ].
	MCPAgentCritiquing value: true during: [
			ruleClasses do: [ :eachRuleClass |
					self
						critiquesOfRuleClass: eachRuleClass
						in: critiqueScope
						runsOn: runsOn
						do: [ :critique :rule :entity |
								hits add: (self critiqueEntryFor: critique rule: rule fallbackEntity: entity).
								hits isFull ifTrue: [ ^ self ] ] ] ]
]

{ #category : 'private - template' }
MCPToolRunCritiques >> scopeQueryFromRequest: request [

	^ self methodScopeQueryFromRequest: request
]

{ #category : 'private - results' }
MCPToolRunCritiques >> searchActivityText [

	^ 'run critiques'
]

{ #category : 'private - template' }
MCPToolRunCritiques >> searchedNoun [

	^ 'critique hit'
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> sourceAnchorForCritique: critique [

	(critique class canUnderstand: #sourceAnchor) ifFalse: [ ^ nil ].
	^ critique sourceAnchor
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> targetEntityFromAnchor: sourceAnchor fallbackEntity: fallbackEntity [

	| entity |
	(sourceAnchor class canUnderstand: #entity) ifFalse: [ ^ fallbackEntity ].
	entity := sourceAnchor entity ifNil: [ ^ fallbackEntity ].
	(self hasCanonicalTargetDataFor: entity) ifTrue: [ ^ entity ].
	^ fallbackEntity
]

{ #category : 'metadata' }
MCPToolRunCritiques >> title [

	^ 'Run Critiques'
]

{ #category : 'private - pagination' }
MCPToolRunCritiques >> uncountedPageLimit [
	"A run over the whole image stops as soon as its page is full, so a short page comes sooner."

	^ 20
]
