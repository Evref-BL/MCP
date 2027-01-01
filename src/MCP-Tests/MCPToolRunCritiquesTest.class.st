"
Tests critique_run against temporary fixture code so results do not depend on unrelated image contents.
"
Class {
	#name : 'MCPToolRunCritiquesTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'running' }
MCPToolRunCritiquesTest >> callCritiqueRunWithArguments: arguments [

	^ self callToolNamed: MCPToolRunCritiques toolName withArguments: arguments
]

{ #category : 'running' }
MCPToolRunCritiquesTest >> compileAssignmentsInBlocks: aNumber [
	"A method of the fixture with that many hits of ReAssignmentInBlockRule. The fixture has two others."

	self compileFixtureMethodSource: (String streamContents: [ :stream |
				 stream
					 nextPutAll: 'manyAssignmentsInBlocksProbe';
					 lf;
					 lf;
					 tab;
					 nextPutAll: '| value |'.
				 1 to: aNumber do: [ :index |
						 stream
							 lf;
							 tab;
							 nextPutAll: '[ value := ';
							 print: index;
							 nextPutAll: ' ] ensure: [  ].' ].
				 stream
					 lf;
					 tab;
					 nextPutAll: '^ value' ])
]

{ #category : 'running' }
MCPToolRunCritiquesTest >> compileFixtureMethodSource: source [

	self ensureMethodSource: source protocol: 'tests' on: self fixtureClass
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> compileReportsConcatenation [
	"Whether method_compile reports MCPStringConcatenationRule for the concatenation probe, compiled into the fixture."

	| result |
	result := self callToolNamed: 'method_compile' withArguments: {
			          (#class -> self fixtureClassName).
			          (#source -> self concatenationSource).
			          (#protocol -> 'tests') } asDictionary.
	^ ((self dataFrom: result) at: #critiques ifAbsent: [ #(  ) ]) anySatisfy: [ :each |
		  (each at: #ruleClass) = MCPStringConcatenationRule name ]
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> concatenationHitsNamingTheRule: namesTheRule [
	"The hits of MCPStringConcatenationRule in the fixture, asking for it by name or for every rule."

	| arguments |
	arguments := Dictionary new.
	arguments at: #scope put: { (#classes -> { self fixtureClassName }) } asDictionary.
	namesTheRule ifTrue: [ arguments at: #ruleClasses put: { MCPStringConcatenationRule name } ].
	^ ((self dataForArguments: arguments) at: #rules) select: [ :each | (each at: #ruleClass) = MCPStringConcatenationRule name ]
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> concatenationSource [

	^ 'concatenationProbe: aName ^ ''<'' , aName , ''>'''
]

{ #category : 'running' }
MCPToolRunCritiquesTest >> dataForArguments: arguments [

	^ self dataFrom: (self callCritiqueRunWithArguments: arguments)
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> fixtureClass [

	^ self classNamed: self fixtureClassName
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> fixtureClassName [

	^ 'MCPCritiqueRunFixture'
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> hitsOnPagesOf: aTool [
	"The hits on all pages of a run of every rule over the fixture, as aTool answers them. A call that found nothing yet is made again."

	| hits offset |
	hits := OrderedCollection new.
	offset := 0.
	[ offset isNil ] whileFalse: [
			| result |
			result := (aTool executeWithRequest: (aTool requestFromToolCallArguments: {
						            (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
						            (#offset -> offset) } asDictionary)) asJRPCJSON.
			(self resultIndicatesError: result) ifFalse: [
					| data |
					data := self dataFrom: result.
					(data at: #rules) do: [ :group | (group at: #hits) do: [ :hit | hits add: (group at: #ruleClass) -> hit ] ].
					offset := data at: #nextOffset ifAbsent: [ nil ] ] ].
	^ hits asArray
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> imageSummaryAt: offset [
	"What a run of ReAssignmentInBlockRule over the whole image says from offset on, in an image that holds only the fixture."

	| arguments hits scopeQuery tool |
	tool := MCPToolRunCritiques new.
	arguments := {
		             (#ruleClasses -> { ReAssignmentInBlockRule name }).
		             (#offset -> offset) } asDictionary.
	scopeQuery := MCPOneClassImageScopeQuery new onlyClass: self fixtureClass.
	hits := tool queryEntriesForRequest: (MCPToolRequest tool: tool arguments: arguments) scopeQuery: scopeQuery.
	^ self summaryOf: tool forArguments: arguments page: (tool queryPageForEntries: hits limit: tool defaultPageLimit offset: offset)
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> manifestBuilder [
	"A manifest for the fixture's package, made the way the browser makes one when a person bans a critique."

	^ TheManifestBuilder of: self fixtureClass
]

{ #category : 'running' }
MCPToolRunCritiquesTest >> removeFixtureClass [

	self removeClassNamed: self fixtureClassName
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> removeFixtureManifest [

	(self packageOrganizer hasPackage: self generatedPackageName) ifFalse: [ ^ self ].
	(self packageOrganizer packageNamed: self generatedPackageName) packageManifestOrNil ifNotNil: [ :manifest |
		self removeClassNamed: manifest name ]
]

{ #category : 'running' }
MCPToolRunCritiquesTest >> ruleClassNamesFromData: data [

	^ (data at: #rules) collect: [ :each | each at: #ruleClass ]
]

{ #category : 'running' }
MCPToolRunCritiquesTest >> selectorsHitBy: aRuleClass [

	| data |
	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			        (#ruleClasses -> { aRuleClass name }) } asDictionary.
	^ ((data at: #rules) flatCollect: [ :each | each at: #hits ])
		  collect: [ :each | ((each at: #method) copyAfterLast: $>) asSymbol ]
		  as: Set
]

{ #category : 'running' }
MCPToolRunCritiquesTest >> setUp [

	super setUp.
	self removeFixtureManifest.
	self removeFixtureClass.
	self
		createClassNamed: self fixtureClassName
		superclassName: Object name
		slots: #(  )
		classSlots: #(  ).
	self compileFixtureMethodSource: 'assignmentInBlockProbe

	| value |
	[ value := 1 ] ensure: [  ].
	^ value'.
	self compileFixtureMethodSource: 'secondAssignmentInBlockProbe

	| value |
	[ value := 2 ] ensure: [  ].
	^ value'
]

{ #category : 'running' }
MCPToolRunCritiquesTest >> tearDown [

	self removeFixtureManifest.
	self removeFixtureClass.
	super tearDown
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testACodeChangeDuringARunOutdatesItsHits [
	"Another call can change code while the rules run, so the hits of that run are not what a later page would find."

	| changing request tool unchanged |
	tool := MCPToolRunCritiques new.
	request := MCPToolRequest tool: tool arguments: { (#offset -> 1) } asDictionary.
	changing := MCPCountingScopeQuery new
		            classNames: { self fixtureClassName };
		            whenGathered: [ self compileAssignmentsInBlocks: 1 ];
		            yourself.
	tool queryEntriesForRequest: request scopeQuery: changing.
	unchanged := MCPCountingScopeQuery new
		             classNames: { self fixtureClassName };
		             yourself.
	tool queryEntriesForRequest: request scopeQuery: unchanged.
	self assert: unchanged methodsCount equals: 1
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testALaterPageDoesNotRunTheRulesAgain [
	"The hits the last run kept answer it, until code changes. A first page always runs the rules."

	| methodsCountAt tool |
	tool := MCPToolRunCritiques new.
	methodsCountAt := [ :offset |
		                  | scopeQuery |
		                  scopeQuery := MCPCountingScopeQuery new
			                                classNames: { self fixtureClassName };
			                                yourself.
		                  tool
			                  queryEntriesForRequest: (MCPToolRequest tool: tool arguments: { (#offset -> offset) } asDictionary)
			                  scopeQuery: scopeQuery.
		                  scopeQuery methodsCount ].
	self assert: (methodsCountAt value: 1) equals: 1.
	self assert: (methodsCountAt value: 1) equals: 0.
	self assert: (methodsCountAt value: 0) equals: 1.
	self assert: (methodsCountAt value: 1) equals: 0.
	self compileAssignmentsInBlocks: 1.
	self assert: (methodsCountAt value: 1) equals: 1
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testALaterPageOfAnUncountedScopeGoesOnWithTheRun [
	"A run over the whole image stops when its page is full. The next page runs no rule again on what the page before it holds."

	| scopeQuery tool |
	self compileAssignmentsInBlocks: 45.
	tool := MCPToolRunCritiques new.
	#( 0 20 40 ) do: [ :offset |
			| run |
			scopeQuery := MCPOneClassImageScopeQuery new onlyClass: self fixtureClass.
			run := tool
				       queryEntriesForRequest: (MCPToolRequest tool: tool arguments: {
							        (#ruleClasses -> { ReAssignmentInBlockRule name }).
							        (#offset -> offset) } asDictionary)
				       scopeQuery: scopeQuery.
			self assert: run identicalTo: tool keptRuns first ].
	self assert: tool keptRuns size equals: 1
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testAMethodNamedBesideItsClassIsCheckedOnce [

	| data |
	data := self dataForArguments: {
			        (#scope -> {
				         (#classes -> { self fixtureClassName }).
				         (#methods -> { (self fixtureClassName , '>>assignmentInBlockProbe') }) } asDictionary).
			        (#ruleClasses -> {
				         ReAssignmentInBlockRule name.
				         ReNoClassCommentRule name }) } asDictionary.
	self assert: ((data at: #rules) collect: [ :each | (each at: #ruleClass) -> (each at: #hits) size ] as: Array) equals: {
			(ReAssignmentInBlockRule name -> 2).
			(ReNoClassCommentRule name -> 1) }
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testARuleClassThatNamesNoRuleIsSaidByTheLookup [
	"A misspelt rule suggests the rules critique_run runs; a global variable and a class that runs no critique each say what they are not."

	| error result |
	result := self callCritiqueRunWithArguments: {
			          (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			          (#ruleClasses -> #( 'ReAssignmentInBlockRul' )) } asDictionary.
	error := self errorFrom: result.
	self assert: (result at: #isError).
	self assert: (error at: #errorCode) equals: 'CritiqueRuleNotFound'.
	self assert: (error at: #ruleClass) equals: 'ReAssignmentInBlockRul'.
	self assert: ((error at: #message) beginsWith: 'Critique rule ReAssignmentInBlockRul does not exist. Did you mean: ').
	self assert: ((error at: #suggestions) includes: ReAssignmentInBlockRule name).
	result := self callCritiqueRunWithArguments: {
			          (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			          (#ruleClasses -> #( 'Transcript' )) } asDictionary.
	error := self errorFrom: result.
	self assert: (error at: #errorCode) equals: 'NotAClass'.
	self assert: (error at: #message) equals: 'Transcript is a global variable, not a critique rule.'.
	result := self callCritiqueRunWithArguments: {
			          (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			          (#ruleClasses -> #( 'Object' )) } asDictionary.
	error := self errorFrom: result.
	self assert: (error at: #errorCode) equals: 'InvalidCritiqueRule'.
	self assert: (error at: #message) equals: 'Object is not a critique rule class.'
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testARuleThatProposesANodeLeavesTheMethodItsNodes [
	"ReGuardClauseRule proposes a method made of nodes of the one it reads. The rules that follow read the same tree, and ask its nodes for their method."

	| run scope tree |
	self compileFixtureMethodSource: 'guardProbe: aBoolean

	aBoolean ifTrue: [
		self inform: ''one''.
		self inform: ''two'' ]'.
	scope := MCPCritiqueScope on: (MCPCompiledMethodScopeQuery new
			          classNames: { self fixtureClassName };
			          yourself).
	run := MCPCritiqueRun
		       ruleClasses: { ReGuardClauseRule }
		       scope: scope
		       runsOn: [ :rule :method | true ]
		       entry: [ :critique :rule :method | critique ].
	[ run isComplete ] whileFalse: [ run step ].
	self assert: run entries size equals: 1.
	tree := scope treeOf: self fixtureClass >> #guardProbe:.
	tree nodesDo: [ :node | self assert: node methodNode identicalTo: tree ]
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testAsksANodeRuleWhetherItWantsTheMethod [
	"ReDoNotSendSuperInitializeInClassSideRule is about the class side and says so in shouldCheckMethod:. An instance-side initialize sending super initialize is what it exists to leave alone."

	| data hits |
	self compileFixtureMethodSource: 'initialize

	super initialize.
	self assignmentInBlockProbe'.
	self
		ensureMethodSource: 'initialize

	super initialize.
	self new'
		protocol: 'tests'
		on: self fixtureClass class.

	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			        (#ruleClasses -> { ReDoNotSendSuperInitializeInClassSideRule name }) } asDictionary.
	hits := (data at: #rules) flatCollect: [ :each | each at: #hits ].
	self assert: (hits collect: [ :each | each at: #method ] as: Array) equals: { (self fixtureClassName , ' class>>initialize') }
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testCollectionAssertionsOnlyWhereTheAsserterHasThem [
	"Object answers assert: and has no assertEmpty:."

	self compileFixtureMethodSource: 'objectEmptyProbe: aCollection

	self assert: aCollection isEmpty'.
	self compileFixtureMethodSource: 'testEmptyProbe: aTest on: aCollection

	aTest assert: aCollection isEmpty'.

	self assert: (self selectorsHitBy: MCPCollectionAssertionRule) equals: (Set with: #testEmptyProbe:on:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testDeniesOnlyWhereDenyIsUnderstood [
	"Object answers assert: and has no deny:."

	self compileFixtureMethodSource: 'objectAssertProbe: aBoolean

	self assert: aBoolean not'.
	self compileFixtureMethodSource: 'testAssertProbe: aTest

	aTest assert: aTest isEmpty not'.

	self assert: (self selectorsHitBy: MCPDenyRule) equals: (Set with: #testAssertProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testDetectIfFoundOnlyWhereNothingReadsTheAnswer [
	"detect:ifFound: answers the collection, not what its block answers."

	self compileFixtureMethodSource: 'unusedAnswerProbe: aCollection

	(aCollection detect: [ :each | each odd ] ifNone: [ nil ]) ifNotNil: [ :found | found printString ]'.
	self compileFixtureMethodSource: 'returnedAnswerProbe: aCollection

	^ (aCollection detect: [ :each | each odd ] ifNone: [ nil ]) ifNotNil: [ :found | found printString ]'.
	self compileFixtureMethodSource: 'bothBranchesProbe: aCollection

	^ (aCollection detect: [ :each | each odd ] ifNone: [ nil ]) ifNil: [ 0 ] ifNotNil: [ :found | found ]'.

	self assert: (self selectorsHitBy: MCPDetectIfFoundRule) equals: (Set with: #unusedAnswerProbe: with: #bothBranchesProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testDoesNotRecommendAConditionalThatChangesTheAnswer [

	| groups |
	self compileFixtureMethodSource: 'conditional: x ^ x isNil ifTrue: [ 1 ]'.
	groups := (self dataForArguments: {
			           (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			           (#ruleClasses -> { ReIsNilAndConditionalRule name }) } asDictionary) at: #rules.
	self assert: groups size equals: 1.
	self deny: (groups first includesKey: #fixable)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testEachElementOnlyForOneStatementWhoseAnswerNothingReads [
	"do: answers the collection, and the rewrite sends to the asserter once per element."

	self compileFixtureMethodSource: 'allProbe: aTest on: aCollection

	aTest assert: (aCollection allSatisfy: [ :each | each odd ])'.
	self compileFixtureMethodSource: 'noneProbe: aTest on: aCollection

	aTest deny: (aCollection anySatisfy: [ :each | each odd ])'.
	self compileFixtureMethodSource: 'twoStatementsProbe: aTest on: aCollection

	aTest assert: (aCollection allSatisfy: [ :each | each printString. each odd ])'.
	self compileFixtureMethodSource: 'answeredProbe: aTest on: aCollection

	^ aTest assert: (aCollection allSatisfy: [ :each | each odd ])'.
	self compileFixtureMethodSource: 'computedAsserterProbe: aTest on: aCollection

	aTest yourself assert: (aCollection allSatisfy: [ :each | each odd ])'.

	self assert: (self selectorsHitBy: MCPAssertEachElementRule) equals: (Set with: #allProbe:on: with: #noneProbe:on:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testFirstOfSeveralPagesCountsTheHitsOfEachRule [
	"The rule a page ends in, and those after it, are counted whole. The next page does not count again, and neither does an answer of one page, which lists every hit."

	| arguments counted pageSize rules |
	pageSize := MCPToolRunCritiques new defaultPageLimit.
	rules := {
		         ReAssignmentInBlockRule.
		         ReNoClassCommentRule } collect: [ :each | each name asString ].
	arguments := {
		             (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
		             (#ruleClasses -> rules) } asDictionary.
	self deny: ((self dataForArguments: arguments) includesKey: #hitsByRule).
	self compileAssignmentsInBlocks: pageSize.
	counted := (self dataForArguments: arguments) at: #hitsByRule.
	self assert: counted size equals: 2.
	self assert: (counted at: rules first) equals: pageSize + 2.
	self assert: (counted at: rules second) equals: 1.
	self
		assert: ((self textFrom: (self callCritiqueRunWithArguments: arguments)) lines at: 2)
		equals: ('Hits by rule: {1} {2}, {3} 1' format: {
					 rules first.
					 (pageSize + 2).
					 rules second }).
	arguments at: #offset put: pageSize.
	self deny: ((self dataForArguments: arguments) includesKey: #hitsByRule)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testFlagsCascadedStreamWrites [
	"<< answers the stream, so a cascade of writes says the same thing with more punctuation. A cascade pattern matches a cascade of its own length and no other, so a cascade past two is its own case."

	self compileFixtureMethodSource: 'cascadedStreamWriteProbe

	^ String streamContents: [ :stream |
		stream
			<< ''first'';
			<< ''second'' ]'.
	self compileFixtureMethodSource: 'longCascadedStreamWriteProbe

	^ String streamContents: [ :stream |
		stream
			<< ''first'';
			<< ''second'';
			<< ''third'';
			<< ''fourth'';
			<< ''fifth'' ]'.

	self
		assert: (self selectorsHitBy: MCPStreamWriteCascadeRule)
		equals: (Set with: #cascadedStreamWriteProbe with: #longCascadedStreamWriteProbe)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testHitQuotesALongUnimplementedSendFromItsSelector [
	"A hit on a send that nothing implements, too long to quote whole, is quoted from its first keyword, on that keyword's line, as a compile's critique of it is."

	| data hit |
	self compileFixtureMethodSource: 'longUnimplementedSendProbe

	^ self printString asSymbol keywords
		  mcpProbeSorted: [ :a :b | a size < b size ]
		  collect: [ :each | each asUppercase asSymbol printString reversed ]'.
	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			        (#ruleClasses -> { ReSentNotImplementedRule name }) } asDictionary.
	hit := ((data at: #rules) first at: #hits) detect: [ :each | (each at: #method) endsWith: '>>longUnimplementedSendProbe' ].
	self assert: (hit at: #line) equals: 4.
	self assert: ((hit at: #code) beginsWith: 'mcpProbeSorted: [ :a :b | a size < b size ] collect: ')
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testHitQuotesItsCodeAcrossLines [
	"The formatter puts a cascade's receiver on a line of its own, so the code a hit on its first message flags starts on a line that holds only the receiver. The quote follows that code onto the next lines, each run of blanks and line breaks read as one space, as a compile's critiques do."

	| data hit |
	self compileFixtureMethodSource: 'cascadeQuoteProbe ^ String streamContents: [ :stream | stream << self printString; cr ]'.
	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			        (#ruleClasses -> { MCPPrintOnStreamRule name }) } asDictionary.
	hit := ((data at: #rules) first at: #hits) first.
	self assert: (hit at: #method) equals: self fixtureClassName , '>>cascadeQuoteProbe'.
	self assert: (hit at: #code) equals: 'stream << self printString'
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testHitWhoseAnchorHasNoIntervalNamesOnlyItsEntity [
	"A search anchor given no string points nowhere in the source; asking it for its interval would fail."

	| critique data rule |
	rule := ReTemporaryNeitherReadNorWrittenRule new.
	critique := ReTrivialCritique withAnchor: (ReSearchStringSourceAnchor entity: self fixtureClass string: nil) by: rule.
	data := MCPToolRunCritiques new hitDataForCritique: critique rule: rule fallbackEntity: self fixtureClass.
	self assert: (data at: #class) asString equals: self fixtureClassName.
	self deny: (data includesKey: #interval)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testKeepsTheRunsOfSeveralScopes [
	"Callers that read the pages of a scope each do not make each other's rules run again."

	| methodsCountIn tool |
	tool := MCPToolRunCritiques new.
	methodsCountIn := [ :className |
		                  | scopeQuery |
		                  scopeQuery := MCPCountingScopeQuery new
			                                classNames: { className };
			                                yourself.
		                  tool
			                  queryEntriesForRequest: (MCPToolRequest tool: tool arguments: { (#offset -> 1) } asDictionary)
			                  scopeQuery: scopeQuery.
		                  scopeQuery methodsCount ].
	self assert: (methodsCountIn value: self fixtureClassName) equals: 1.
	self assert: (methodsCountIn value: 'MCPCurrentConnection') equals: 1.
	self assert: (methodsCountIn value: self fixtureClassName) equals: 0.
	self assert: (methodsCountIn value: 'MCPCurrentConnection') equals: 0
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesBooleanNilBranchesToPharo [
	"ReNilBranchRule says it of ifTrue:ifFalse: already."

	self compileFixtureMethodSource: 'booleanNilBranchProbe: aBoolean

	^ aBoolean ifTrue: [ 42 ] ifFalse: [ nil ]'.
	self compileFixtureMethodSource: 'nilBranchProbe: anObject

	^ anObject ifNil: [ nil ] ifNotNil: [ :present | present printString ]'.

	self assert: (self selectorsHitBy: MCPNilOnlyConditionalRule) equals: (Set with: #nilBranchProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesChainedStreamWritesAlone [

	| data |
	self compileFixtureMethodSource: 'chainedStreamWriteProbe

	^ String streamContents: [ :stream | stream << ''first'' << ''second'' ]'.

	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			        (#ruleClasses -> { MCPStreamWriteCascadeRule name }) } asDictionary.

	self
		assert: ((data at: #rules) allSatisfy: [ :each | (each at: #hits) isEmpty ])
		description: 'A chained write is not a cascade.'
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesConcatenatedArraysAlone [
	"A literal array is a literal too, and a stream would turn its concatenation into a string."

	self compileFixtureMethodSource: 'arrayConcatenationProbe: aCollection

	^ #( 1 ) , aCollection , #( 2 )'.
	self compileFixtureMethodSource: 'stringConcatenationProbe: aString

	^ ''before '' , aString , '' after'''.

	self assert: (self selectorsHitBy: MCPStringConcatenationRule) equals: (Set with: #stringConcatenationProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesIndexedLookupAlone [
	"A sequenceable collection has no at:ifPresent:."

	self compileFixtureMethodSource: 'indexedLookupProbe: aCollection

	(aCollection at: 1 ifAbsent: [ nil ]) ifNotNil: [ :first | first printString ]'.
	self compileFixtureMethodSource: 'keyedLookupProbe: aDictionary

	(aDictionary at: #name ifAbsent: [ nil ]) ifNotNil: [ :name | name printString ]'.

	self assert: (self selectorsHitBy: MCPDictionaryAtIfPresentRule) equals: (Set with: #keyedLookupProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesNotEmptySentToAClassAlone [
	"notEmpty is a collection test. A class answering it is something else, and isNotEmpty is not what it means."

	self compileFixtureMethodSource: 'classReceiverProbe

	^ OrderedCollection notEmpty'.
	self compileFixtureMethodSource: 'selfReceiverProbe

	^ self notEmpty'.
	self compileFixtureMethodSource: 'collectionReceiverProbe: aCollection

	^ aCollection notEmpty'.

	self assert: (self selectorsHitBy: MCPIsNotEmptyRule) equals: (Set with: #collectionReceiverProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesOutAFalsePositiveTheManifestMarks [
	"Banning a critique for a method writes it in the package's manifest as a false positive, and no tool reports it there again."

	| builder |
	self withConcatenationRuleEnabled: true during: [
			self compileFixtureMethodSource: self concatenationSource.
			builder := self manifestBuilder.
			builder
				installFalsePositiveOf: MCPStringConcatenationRule uniqueIdentifierName
				version: MCPStringConcatenationRule identifierMinorVersionNumber.
			builder
				addFalsePositive: self fixtureClass >> #concatenationProbe:
				of: MCPStringConcatenationRule uniqueIdentifierName
				version: MCPStringConcatenationRule identifierMinorVersionNumber.
			self assertEmpty: (self concatenationHitsNamingTheRule: true).
			self deny: self compileReportsConcatenation ]
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesOutAFalsePositiveTheManifestMarksForAClass [
	"A ban on a class holds for its methods, as it does in Renraku."

	| builder |
	self withConcatenationRuleEnabled: true during: [
			self compileFixtureMethodSource: self concatenationSource.
			builder := self manifestBuilder.
			builder
				installFalsePositiveOf: MCPStringConcatenationRule uniqueIdentifierName
				version: MCPStringConcatenationRule identifierMinorVersionNumber.
			builder
				addFalsePositive: self fixtureClass
				of: MCPStringConcatenationRule uniqueIdentifierName
				version: MCPStringConcatenationRule identifierMinorVersionNumber.
			self assertEmpty: (self concatenationHitsNamingTheRule: true).
			self deny: self compileReportsConcatenation ]
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesOutARuleTheImageHasOff [
	"Turning a rule off, or banning it for the image or every image, turns it off for agents too. A caller that names it still gets it."

	self withConcatenationRuleEnabled: false during: [
			self deny: self compileReportsConcatenation.
			self assertEmpty: (self concatenationHitsNamingTheRule: false).
			self denyEmpty: (self concatenationHitsNamingTheRule: true) ]
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesOutARuleThePackageRejects [
	"Renraku's live critiques do not read rejectRules, but the critique browser does, and so does MCP."

	self withConcatenationRuleEnabled: true during: [
			self compileFixtureMethodSource: self concatenationSource.
			self manifestBuilder addRejectRule: MCPStringConcatenationRule uniqueIdentifierName.
			self assertEmpty: (self concatenationHitsNamingTheRule: true).
			self deny: self compileReportsConcatenation ]
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLeavesSmalltalkAloneWhereItAnswersNoGlobal [
	"Smalltalk vm, image and session answer the running system, text naming Smalltalk globals is for a reader, an argument named Smalltalk is not the global, and a cascade sends Smalltalk its other messages too."

	self compileFixtureMethodSource: 'globalsProbe

	^ Smalltalk globals at: #Object'.
	self compileFixtureMethodSource: 'forwardedProbe

	^ Smalltalk allClasses size'.
	self compileFixtureMethodSource: 'runningSystemProbe
	"Smalltalk globals"

	^ { Smalltalk vm. Smalltalk image. Smalltalk session. ''Smalltalk globals'' }'.
	self compileFixtureMethodSource: 'sameNameProbe: Smalltalk

	^ { Smalltalk globals. Smalltalk allClasses }'.
	self compileFixtureMethodSource: 'cascadeProbe

	^ { Smalltalk at: #Object; vm. Smalltalk vm; at: #Object. Smalltalk globals; vm }'.

	self assert: (self selectorsHitBy: MCPSmalltalkGlobalsRule) equals: (Set with: #globalsProbe with: #forwardedProbe)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testLiftsOnlyWhatStaysReadable [
	"Lifting a send whose arguments are blocks leaves blocks inside a conditional, and lifting a return out of an assignment does not parse."

	self compileFixtureMethodSource: 'commonSendProbe: aBoolean

	aBoolean ifTrue: [ self inform: ''yes'' ] ifFalse: [ self inform: ''no'' ]'.
	self compileFixtureMethodSource: 'commonReturnProbe: aBoolean

	aBoolean ifTrue: [ ^ 1 ] ifFalse: [ ^ 2 ]'.
	self compileFixtureMethodSource: 'blockArgumentProbe: aBoolean

	aBoolean ifTrue: [ self in: [ :me | me ] ] ifFalse: [ self in: [ :me | me printString ] ]'.
	self compileFixtureMethodSource: 'assignedReturnProbe: aBoolean

	| value |
	value := aBoolean ifTrue: [ ^ 1 ] ifFalse: [ ^ 2 ].
	^ value'.

	self assert: (self selectorsHitBy: MCPLiftCommonSendRule) equals: (Set with: #commonSendProbe: with: #commonReturnProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testMCPRulesAnswerOnlyAnAgent [
	"The browser and Iceberg critique as Renraku does, outside MCPAgentCritiquing, so MCP's rules say nothing there."

	| isConcatenation method |
	isConcatenation := [ :each | each rule class = MCPStringConcatenationRule ].
	self withConcatenationRuleEnabled: true during: [
			self compileFixtureMethodSource: self concatenationSource.
			method := self fixtureClass >> #concatenationProbe:.
			self deny: (method critiques anySatisfy: isConcatenation).
			self assert: ((MCPAgentCritiquing value: true during: [ method critiques ]) anySatisfy: isConcatenation).
			self assert: self compileReportsConcatenation.
			self denyEmpty: (self concatenationHitsNamingTheRule: false) ]
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testMarksTheRulesMethodRewriteCanApply [

	| concatenationRule renrakuRule |
	self compileFixtureMethodSource: self concatenationSource.
	concatenationRule := self concatenationHitsNamingTheRule: true.
	renrakuRule := (self dataForArguments: {
			                (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			                (#ruleClasses -> { ReAssignmentInBlockRule name }) } asDictionary) at: #rules.
	"A rule method_rewrite can apply says so."
	self assert: concatenationRule size equals: 1.
	self assert: (concatenationRule first at: #fixable).
	"One it cannot does not claim it."
	self deny: (renrakuRule first includesKey: #fixable)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testOnlyRecommendsTheCollectionConversionItCanApply [

	| groups |
	self compileFixtureMethodSource: 'keys: items ^ (items collect: #key) asArray'.
	self compileFixtureMethodSource: 'values ^ (#(1 2) collect: #odd) asOrderedCollection'.
	groups := (self dataForArguments: {
			           (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			           (#ruleClasses -> { MCPCollectConversionRule name }) } asDictionary) at: #rules.
	self assert: groups size equals: 1.
	self assert: (groups first at: #fixable).
	self assert: ((groups first at: #hits) collect: [ :hit | hit at: #method ]) equals: { (self fixtureClassName , '>>values') }
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testPagesOfARunThatIsStoppedHoldWhatOneRunFinds [

	| hits |
	self compileAssignmentsInBlocks: 120.
	hits := self hitsOnPagesOf: MCPToolRunCritiques new.
	self assert: hits size > 100.
	self
		assert: (self hitsOnPagesOf: (MCPToolRunCritiques new
					  timeLimitMilliseconds: 5;
					  yourself))
		equals: hits
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testPaginatesIndividualCritiqueHits [
	"A page is the tool's own size, so what a caller sets is where it starts."

	| firstData firstRule secondData secondRule |
	firstData := self dataForArguments: {
		             (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
		             (#ruleClasses -> { ReAssignmentInBlockRule name }) } asDictionary.
	firstRule := (firstData at: #rules) first.
	self deny: (firstData includesKey: #nextOffset).
	self assert: (firstRule at: #hits) size equals: 2.
	secondData := self dataForArguments: {
		              (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
		              (#ruleClasses -> { ReAssignmentInBlockRule name }).
		              (#offset -> 1) } asDictionary.
	secondRule := (secondData at: #rules) first.
	self assert: (secondRule at: #hits) size equals: 1.
	self assert: ((secondRule at: #hits) first at: #method) equals: self fixtureClassName , '>>secondAssignmentInBlockProbe'
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testPrintsOnlyWhereNothingReadsTheWrite [
	"nextPutAll: answers what it wrote and print: the stream, and a print: inside a chain of << needs parentheses."

	self compileFixtureMethodSource: 'statementProbe: aStream

	aStream nextPutAll: 42 printString'.
	self compileFixtureMethodSource: 'cascadeProbe: aStream

	aStream
		nextPutAll: 42 printString;
		cr'.
	self compileFixtureMethodSource: 'chainProbe: aStream

	aStream << ''answer: '' << 42 printString'.
	self compileFixtureMethodSource: 'answeredProbe: aStream

	^ aStream nextPutAll: 42 printString'.

	self assert: (self selectorsHitBy: MCPPrintOnStreamRule) equals: (Set with: #statementProbe: with: #cascadeProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testReadsTheArgumentsOfAGlobalSendWithTheRulesThatFollow [
	"MCPSmalltalkGlobalsRule proposes the same send to another receiver, and ReBadMessageRule then asks the arguments of the send for the class of their method."

	| data |
	self compileFixtureMethodSource: 'globalsProbe: anObject

	^ Smalltalk includesKey: (anObject isKindOf: Class)'.
	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			        (#ruleClasses -> {
				         MCPSmalltalkGlobalsRule name.
				         ReBadMessageRule name }) } asDictionary.
	self assert: ((data at: #rules) collect: [ :each | each at: #ruleClass ] as: Array) equals: {
			MCPSmalltalkGlobalsRule name asString.
			ReBadMessageRule name asString }
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testReturnsScopeWarnings [

	| result warnings |
	result := self callCritiqueRunWithArguments: {
			          (#scope -> { (#classes -> { 'MCPDefinitelyMissingCritiqueRunClass' }) } asDictionary).
			          (#ruleClasses -> { ReAssignmentInBlockRule name }) } asDictionary.
	warnings := self warningsFrom: result.
	self assert: (warnings anySatisfy: [ :each | each includesSubstring: 'MCPDefinitelyMissingCritiqueRunClass' ])
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testRunsARuleThePackageForces [
	"A manifest's forcedRules run on its package though the image has them off."

	self withConcatenationRuleEnabled: false during: [
			self compileFixtureMethodSource: self concatenationSource.
			self manifestBuilder.
			self
				ensureMethodSource: 'forcedRules ^ #( #MCPStringConcatenationRule )'
				protocol: 'code-critics'
				on: self fixtureClass package packageManifestOrNil class.
			self assert: self compileReportsConcatenation.
			self denyEmpty: (self concatenationHitsNamingTheRule: false) ]
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testRunsAllCritiquesWhenRuleClassesAreOmitted [

	| data ruleClassNames |
	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary) } asDictionary.
	ruleClassNames := self ruleClassNamesFromData: data.
	self assert: (ruleClassNames includes: ReAssignmentInBlockRule name)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testRunsClassCritiqueWithClassHit [

	| data hit rule |
	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			        (#ruleClasses -> { ReNoClassCommentRule name }) } asDictionary.
	rule := (data at: #rules) first.
	self assert: (rule at: #ruleClass) equals: ReNoClassCommentRule name.
	hit := (rule at: #hits) first.
	self assert: (hit at: #class) equals: self fixtureClassName
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testRunsOnTheMethodsNamed [
	"After a small change, a caller asks about that method alone. The rules on its class are about more than the method, so they do not run."

	| data result |
	self
		ensureMethodSource: 'classSideProbe

	| value |
	[ value := 3 ] ensure: [  ].
	^ value'
		protocol: 'tests'
		on: self fixtureClass class.
	result := self callCritiqueRunWithArguments: { (#scope -> { (#methods -> {
			            (self fixtureClassName , '>>assignmentInBlockProbe').
			            (self fixtureClassName , ' class>>#classSideProbe') }) } asDictionary) } asDictionary.
	self assertEmpty: (self warningsFrom: result).
	data := self dataFrom: result.
	self assert: ((self ruleClassNamesFromData: data) includes: ReAssignmentInBlockRule name).
	self deny: ((self ruleClassNamesFromData: data) includes: ReNoClassCommentRule name).
	self
		assert: (((data at: #rules) flatCollect: [ :each | each at: #hits ]) collect: [ :each | each at: #method ] as: Set)
		equals: {
				(self fixtureClassName , '>>assignmentInBlockProbe').
				(self fixtureClassName , ' class>>classSideProbe') } asSet
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testRunsSelectedNodeCritiqueAndGroupsHitsByRule [

	| data hit hits rule rules |
	data := self dataForArguments: {
			        (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			        (#ruleClasses -> { ReAssignmentInBlockRule name }) } asDictionary.
	rules := data at: #rules.
	self assert: rules size equals: 1.
	rule := rules first.
	self assert: (rule at: #ruleClass) equals: ReAssignmentInBlockRule name.
	self assert: (rule at: #title) equals: ReAssignmentInBlockRule new name.
	self assert: (rule at: #severity) equals: ReAssignmentInBlockRule new severity asString.
	hits := rule at: #hits.
	self assert: hits size equals: 2.
	hit := hits first.
	self assert: (hit at: #method) equals: self fixtureClassName , '>>assignmentInBlockProbe'.
	self assert: (hit includesKey: #interval).
	self assert: (hit at: #line) equals: 4.
	"The code is the flagged statement as the method is stored, each run of blanks read as one space. The fixture is stored as the image's formatter writes it, which is not the same in every Pharo."
	self
		assert: (hit at: #code)
		equals: (self fixtureClass >> #assignmentInBlockProbe) ast statements first sourceCode withSeparatorsCompacted
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testSaysThatTheTimeLimitStoppedTheRules [
	"A run that found nothing yet is refused, with what to do. One that found something answers it."

	| request run tool |
	tool := MCPToolRunCritiques new
		        timeLimitMilliseconds: 0;
		        yourself.
	request := tool requestFromToolCallArguments: {
			           (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			           (#ruleClasses -> {
				            ReAssignmentInBlockRule name.
				            ReNoClassCommentRule name }) } asDictionary.
	self
		assert: (self textFrom: (tool executeWithRequest: request) asJRPCJSON)
		equals:
		'The time limit stopped the rules: 0 of 2 rules are done. They have found no hit from offset 0 on yet. Call again with the same offset: the rules go on from where they stopped, unless code changed since.'.
	run := tool keptRuns first.
	[ run entries isEmpty ] whileTrue: [ run step ].
	self
		assert: (self summaryFrom: (tool executeWithRequest: request) asJRPCJSON)
		equals:
			('First 1 critique hit in {1}. Line numbers count each method as stored; method_get shows it. The time limit stopped the rules: 0 of 2 rules are done. Next page: offset 1.'
				 format: { self fixtureClassName })
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testScopeWarningsNameTheirKey [

	| result warnings |
	result := self callCritiqueRunWithArguments: {
			          (#scope -> {
				           (#classes -> #( 'Zzqxw' )).
				           (#packages -> #( 'Zzqxw-Package' )) } asDictionary).
			          (#ruleClasses -> { ReAssignmentInBlockRule name }) } asDictionary.
	warnings := self warningsFrom: result.
	self assert: warnings size equals: 2.
	self
		assertCollection: warnings
		hasSameElements:
		#( 'Class Zzqxw does not exist, so scope.classes skipped it.' 'Package Zzqxw-Package does not exist, so scope.packages skipped it.' )
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testSkipsAMethodThatDoesNotExist [
	"A method that is misspelt, or of a class that is, leaves the others to be checked."

	| result |
	result := self callCritiqueRunWithArguments: {
			          (#scope -> { (#methods -> {
				            (self fixtureClassName , '>>assignmentInBlockProbe').
				            (self fixtureClassName , '>>printOn:').
				            'Zzqxw>>probe'.
				            'probe' }) } asDictionary).
			          (#ruleClasses -> { ReAssignmentInBlockRule name }) } asDictionary.
	self assert:
		((self summaryFrom: result) beginsWith: ('1 critique hit in {1}>>assignmentInBlockProbe.' format: { self fixtureClassName })).
	self assertCollection: (self warningsFrom: result) hasSameElements: {
			('Method {1}>>printOn: does not exist. {1} inherits Object>>printOn:. scope.methods skipped it.' format:
				 { self fixtureClassName }).
			'Class Zzqxw does not exist, so scope.methods skipped it.'.
			'Could not read ''probe'' as a method. Write a method as Class>>selector, or Class class>>selector for the class side. scope.methods skipped it.' }
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testSpecificExceptionOnlyForErrorOrException [
	"A handler that looks at the exception checks what was signaled."

	self compileFixtureMethodSource: 'errorProbe: aTest

	aTest should: [ 1 / 0 ] raise: Error'.
	self compileFixtureMethodSource: 'describedExceptionProbe: aTest

	aTest should: [ 1 / 0 ] raise: Exception description: ''divides'''.
	self compileFixtureMethodSource: 'zeroDivideProbe: aTest

	aTest should: [ 1 / 0 ] raise: ZeroDivide'.
	self compileFixtureMethodSource: 'checkedErrorProbe: aTest

	aTest should: [ 1 / 0 ] raise: Error withExceptionDo: [ :error | aTest assert: error class equals: ZeroDivide ]'.

	self assert: (self selectorsHitBy: MCPSpecificExceptionRule) equals: (Set with: #errorProbe: with: #describedExceptionProbe:)
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testSummaryCountsAPageThatHoldsEveryHit [
	"A page from the start that holds every hit counts them, in the singular for one. Only a hit with a line brings the sentence on what line numbers count."

	| summaryFor |
	summaryFor := [ :ruleClass :className |
		              self summaryFrom: (self callCritiqueRunWithArguments: {
					               (#scope -> { (#classes -> { className }) } asDictionary).
					               (#ruleClasses -> { ruleClass name }) } asDictionary) ].
	self
		assert: (summaryFor value: ReAssignmentInBlockRule value: self fixtureClassName)
		equals:
		('2 critique hits in {1}. Line numbers count each method as stored; method_get shows it.' format: { self fixtureClassName }).
	self
		assert: (summaryFor value: ReNoClassCommentRule value: self fixtureClassName)
		equals: ('1 critique hit in {1}.' format: { self fixtureClassName }).
	self
		assert: (summaryFor value: ReUsesTrueRule value: self fixtureClassName)
		equals: ('No critique hits in {1}.' format: { self fixtureClassName }).
	self
		assert: (summaryFor value: ReUsesTrueRule value: 'MCPDefinitelyMissingCritiqueRunClass')
		equals: 'No critique hits: the scope names nothing that exists.'
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testSummaryNeverStatesATotalItDidNotCount [
	"A run over the whole image stops one hit past the page, so a page says which hits it holds, and how many there are in all only once the run came to its end."

	self compileAssignmentsInBlocks: 45.
	self
		assert: (self imageSummaryAt: 0)
		equals:
		'First 20 critique hits in the image. Line numbers count each method as stored; method_get shows it. Next page: offset 20.'.
	self
		assert: (self imageSummaryAt: 20)
		equals:
		'Critique hits 21 to 40 in the image. Line numbers count each method as stored; method_get shows it. Next page: offset 40.'.
	self
		assert: (self imageSummaryAt: 40)
		equals: 'Critique hits 41 to 47 of 47 in the image. Line numbers count each method as stored; method_get shows it.'
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testSummaryOfEachPageCountsEveryHitOfTheScope [

	| pageSize summaryAt total |
	pageSize := MCPToolRunCritiques new defaultPageLimit.
	total := pageSize * 2 + 1.
	self compileAssignmentsInBlocks: total - 2.
	summaryAt := [ :offset |
		             self summaryFrom: (self callCritiqueRunWithArguments: {
					              (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
					              (#ruleClasses -> { ReAssignmentInBlockRule name }).
					              (#offset -> offset) } asDictionary) ].
	{
		(0 -> '{1} of {3} critique hits in {4}. Line numbers count each method as stored; method_get shows it. Next page: offset {1}.').
		(pageSize
		 ->
		 'Critique hits {5} to {2} of {3} in {4}. Line numbers count each method as stored; method_get shows it. Next page: offset {2}.').
		(pageSize * 2 -> 'Critique hit {3} of {3} in {4}. Line numbers count each method as stored; method_get shows it.').
		(total -> 'No critique hits from offset {3} in {4}.') } do: [ :each |
			self assert: (summaryAt value: each key) equals: (each value format: {
						 pageSize.
						 (pageSize * 2).
						 total.
						 self fixtureClassName.
						 (pageSize + 1) }) ]
]

{ #category : 'tests' }
MCPToolRunCritiquesTest >> testTextReadsRuleThenHitsByLine [
	"A rule reads as its class, whether it is an error, its title, and whether method_rewrite can apply it; its hits follow two spaces in, a method with the line of its stored source and the code there, a class by its name."

	| lines result tool |
	self compileFixtureMethodSource: 'joinProbe: first with: second ^ first , ''-'' , second'.
	self compileFixtureMethodSource: 'trueProbe ^ True'.
	result := self callCritiqueRunWithArguments: {
			          (#scope -> { (#classes -> { self fixtureClassName }) } asDictionary).
			          (#ruleClasses -> {
				           MCPStringConcatenationRule name.
				           ReNoClassCommentRule name.
				           ReUsesTrueRule name }) } asDictionary.
	lines := ((result at: #content) first at: #text) lines allButFirst.
	self assert: lines asArray equals: {
			(String streamContents: [ :stream |
				 stream << 'MCPStringConcatenationRule: ' << MCPStringConcatenationRule new name << '. method_rewrite can apply it.' ]).
			(String streamContents: [ :stream |
				 stream << '  ' << self fixtureClassName << '>>joinProbe:with: line 3: first , ''-'' , second' ]).
			(String streamContents: [ :stream | stream << 'ReNoClassCommentRule: ' << ReNoClassCommentRule new name ]).
			(String streamContents: [ :stream | stream << '  ' << self fixtureClassName ]).
			(String streamContents: [ :stream | stream << 'ReUsesTrueRule (error): ' << ReUsesTrueRule new name ]).
			(String streamContents: [ :stream | stream << '  ' << self fixtureClassName << '>>trueProbe line 3: True' ]) }.
	tool := MCPToolRunCritiques new.
	self
		assert: (String streamContents: [ :stream |
					 tool ruleTextOn: stream for: {
							 (#ruleClass -> 'MCPExampleRule').
							 (#title -> 'Do it this way.').
							 (#fixable -> true) } asDictionary ])
		equals: (String streamContents: [ :stream | stream lf << 'MCPExampleRule: Do it this way. method_rewrite can apply it.' ]).
	self
		assert: (String streamContents: [ :stream | tool hitTextOn: stream for: { (#package -> 'Zoo-Animals') } asDictionary ])
		equals: (String streamContents: [ :stream | stream lf << '  package Zoo-Animals' ])
]

{ #category : 'private' }
MCPToolRunCritiquesTest >> withConcatenationRuleEnabled: aBoolean during: aBlock [

	| previous |
	previous := MCPStringConcatenationRule enabled.
	MCPStringConcatenationRule enabled: aBoolean.
	aBlock ensure: [ MCPStringConcatenationRule enabled: previous ]
]
