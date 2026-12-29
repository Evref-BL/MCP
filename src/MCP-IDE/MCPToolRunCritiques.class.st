"
Runs Renraku critique rules over a requested image scope and returns paginated critique hits grouped by rule class.
"
Class {
	#name : 'MCPToolRunCritiques',
	#superclass : 'MCPToolSearch',
	#traits : 'TMCPMethodTool',
	#classTraits : 'TMCPMethodTool classTrait',
	#instVars : [
		'runs',
		'timeLimitMilliseconds'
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
				  self scopeSchemaProperty.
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

{ #category : 'private - running' }
MCPToolRunCritiques >> hasPageOf: aRun offset: offset [
	"Whether aRun has the page before every rule has run. The first page of a scope that can be counted says how many hits each rule has, so there every rule runs first, but for a run that the time limit stopped already."

	| size |
	size := aRun hits size.
	size > (offset + self uncountedPageLimit) ifFalse: [ ^ false ].
	aRun isCountable ifFalse: [ ^ true ].
	^ aRun wasStopped and: [ size > (offset + self defaultPageLimit) ]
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

{ #category : 'private - running' }
MCPToolRunCritiques >> keep: aRun [
	"In place of the run of the same request, and of the oldest when there are many. Runs that code changes outdated go too."

	| others |
	others := self keptRuns reject: [ :each | each hits isOutdated or: [ each hits criteria = aRun hits criteria ] ].
	runs := (others last: (others size min: self maximumKeptRuns - 1)) copyWith: aRun
]

{ #category : 'private - running' }
MCPToolRunCritiques >> keptRuns [

	^ runs ifNil: [ #(  ) ]
]

{ #category : 'private - running' }
MCPToolRunCritiques >> maximumKeptRuns [
	"Several callers can each read the pages of a scope of their own at the same time. A kept run holds its hits, and the methods of its scope until it is complete."

	^ 10
]

{ #category : 'private - methods' }
MCPToolRunCritiques >> methodReferenceForCompiledMethod: aCompiledMethod [

	^ self methodReferenceForBehavior: aCompiledMethod methodClass selector: aCompiledMethod selector
]

{ #category : 'private - running' }
MCPToolRunCritiques >> newRunOf: ruleClasses namedByCaller: namedByCaller scope: scopeQuery criteria: criteria [
	"MCP's own rules answer only an agent, which this is. Rules the caller names run though the image has them off. The run is kept before its rules run, so that a change to code meanwhile outdates its hits too."

	| manifestRules run |
	manifestRules := IdentityDictionary new.
	run := MCPCritiqueRun
		       ruleClasses: ruleClasses
		       scope: (MCPCritiqueScope on: scopeQuery)
		       runsOn: [ :rule :entity |
				       self
					       rule: rule
					       runsOn: entity
					       namedByCaller: namedByCaller
					       manifestRules: manifestRules ]
		       entry: [ :critique :rule :entity | self critiqueEntryFor: critique rule: rule fallbackEntity: entity ].
	run hits keepFor: criteria.
	self keep: run.
	^ run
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

{ #category : 'private - template' }
MCPToolRunCritiques >> queryEntriesForRequest: request scopeQuery: scopeQuery [
	"The run that has the hits of the request. A later page goes on with the run of the page before, as long as its hits are what the rules would find now, so no rule runs twice; its scope is still resolved, for the warnings on it. A first page runs the rules anew, unless a call for it ended before they were through."

	| criteria offset ruleClasses |
	offset := request integerArgumentOrDefaultNamed: 'offset'.
	criteria := scopeQuery asDictionary -> (request uniqueStringCollectionArgumentNamed: 'ruleClasses').
	(self runToGoOnWithFor: criteria offset: offset) ifNotNil: [ :run |
			run isComplete ifTrue: [
					scopeQuery behaviors.
					^ run ] ].
	ruleClasses := self ruleClassesFromRequest: request.
	^ (MCPCritiqueCommand milliseconds: self timeLimitMilliseconds)
		  runFrom: [
				  (self runToGoOnWithFor: criteria offset: offset)
					  ifNil: [
							  self
								  newRunOf: ruleClasses
								  namedByCaller: criteria value isNotEmpty
								  scope: scopeQuery
								  criteria: criteria ]
					  ifNotNil: [ :run |
							  scopeQuery behaviors.
							  run ] ]
		  until: [ :run | self hasPageOf: run offset: offset ];
		  execute
]

{ #category : 'private - pagination' }
MCPToolRunCritiques >> queryPageForEntries: aRun limit: limit offset: offset [
	"Another call can go on with the run meanwhile, so whether it is complete is read first. An incomplete run always has a next page, which goes on with it, and is refused when it has nothing yet for this one."

	| isComplete page pageLimit |
	isComplete := aRun isComplete.
	pageLimit := (isComplete or: [ aRun isCountable ])
		             ifTrue: [ limit ]
		             ifFalse: [ self uncountedPageLimit ].
	page := MCPCritiquePage fromEntries: aRun entries limit: pageLimit offset: offset.
	isComplete ifTrue: [
			^ page
				  countsByKind: aRun hits countsByRule;
				  yourself ].
	page entries ifEmpty: [ self signalNothingYetIn: aRun offset: offset ].
	page returnedCount < pageLimit ifTrue: [ page note: (self stoppedTextFor: aRun) ].
	^ page
		  nextOffset: offset + page returnedCount;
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

	| sentences |
	sentences := OrderedCollection new.
	(page entries anySatisfy: [ :entry | (entry at: #hit) includesKey: #line ]) ifTrue: [
		sentences add: 'Line numbers count each method as stored; method_get shows it.' ].
	page note ifNotNil: [ :note | sentences add: note ].
	^ sentences ifNotEmpty: [ String space join: sentences ] ifEmpty: [ nil ]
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
MCPToolRunCritiques >> runToGoOnWithFor: criteria offset: offset [
	"The kept run whose hits a page from offset is read from, or nil when the rules have to run anew."

	^ self keptRuns
		  detect: [ :each | (each hits answers: criteria) and: [ offset > 0 or: [ each wasStopped and: [ each isComplete not ] ] ] ]
		  ifNone: [ nil ]
]

{ #category : 'private - template' }
MCPToolRunCritiques >> scopeQueryFromRequest: request [

	^ (self scopeQuery: MCPCritiqueScopeQuery new fromRequest: request)
		  methodNames: (self searchScopeStringCollectionNamed: 'methods' fromRequest: request);
		  side: (self searchScopeSideFromRequest: request);
		  yourself
]

{ #category : 'private - schema' }
MCPToolRunCritiques >> scopeSchemaProperty [
	"The scope of the method tools, and single methods, for a caller that changed only those."

	^ self searchScopeSchemaPropertyWith: { (self
			   stringArraySchemaNamed: 'methods'
			   description: 'These methods, as Class>>selector, without the rules on their classes.'
			   itemDescription: nil) } , self methodSearchScopeSchemaProperties
]

{ #category : 'private - results' }
MCPToolRunCritiques >> searchActivityText [

	^ 'run critiques'
]

{ #category : 'private - template' }
MCPToolRunCritiques >> searchedNoun [

	^ 'critique hit'
]

{ #category : 'private - pagination' }
MCPToolRunCritiques >> signalNothingYetIn: aRun offset: offset [

	MCPCommandError
		signalErrorCode: #CritiqueRunStopped
		message: (String streamContents: [ :stream |
					 stream << (self stoppedTextFor: aRun) << ' They have found no hit from offset '.
					 stream print: offset.
					 stream << ' on yet. Call again with the same offset: the rules go on from where they stopped, unless code changed since.' ])
		details: Dictionary new
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> sourceAnchorForCritique: critique [

	(critique class canUnderstand: #sourceAnchor) ifFalse: [ ^ nil ].
	^ critique sourceAnchor
]

{ #category : 'private - pagination' }
MCPToolRunCritiques >> stoppedTextFor: aRun [

	^ String streamContents: [ :stream |
			  stream << 'The time limit stopped the rules: ' << aRun progressText.
			  aRun stuckText ifNotNil: [ :text | stream << ' ' << text << ' Name the other rules in ruleClasses to leave it out.' ] ]
]

{ #category : 'private - entries' }
MCPToolRunCritiques >> targetEntityFromAnchor: sourceAnchor fallbackEntity: fallbackEntity [

	| entity |
	(sourceAnchor class canUnderstand: #entity) ifFalse: [ ^ fallbackEntity ].
	entity := sourceAnchor entity ifNil: [ ^ fallbackEntity ].
	(self hasCanonicalTargetDataFor: entity) ifTrue: [ ^ entity ].
	^ fallbackEntity
]

{ #category : 'private - running' }
MCPToolRunCritiques >> timeLimitMilliseconds [
	"Shorter than the minute many clients wait for an answer, with time left for a last step and for the answer. evaluate has the same."

	^ timeLimitMilliseconds ifNil: [ 50000 ]
]

{ #category : 'private - running' }
MCPToolRunCritiques >> timeLimitMilliseconds: anInteger [
	"For a test, which does not wait that long."

	timeLimitMilliseconds := anInteger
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
