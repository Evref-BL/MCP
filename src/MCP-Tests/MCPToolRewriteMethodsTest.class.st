"
Tests for method_rewrite preview/apply behavior, scope handling, and guardrails.
"
Class {
	#name : 'MCPToolRewriteMethodsTest',
	#superclass : 'MCPToolTestCase',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'private' }
MCPToolRewriteMethodsTest >> addMethodsOneMoreThanAPage [
	"The target class is made afresh for each test, so they go with it."

	1 to: MCPToolRewriteMethods new defaultPageLimit + 1 do: [ :each |
			self targetClass
				compile: (String streamContents: [ :stream | stream << 'pageProbe' << each printString << ' ^ self pageOldValue' ])
				classified: 'tests' ]
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> applyArgumentsForRule: aRule [

	^ {
		  (#rules -> { aRule }).
		  (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
		  (#confirm -> true) } asDictionary
]

{ #category : 'asserting' }
MCPToolRewriteMethodsTest >> assertRefuses: rules after: passes because: reason [

	| before error result |
	before := self targetClass methods collect: [ :method | method selector -> method sourceCode ].
	result := self callToolWith: {
			          (#rules -> rules).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
			          (#confirm -> true) } asDictionary.
	self assert: (result at: #isError).
	error := self errorFrom: result.
	self assert: (error at: #errorCode) equals: 'RewriteDoesNotSettle'.
	self assert: (error at: #passes) equals: passes.
	self assert: (error at: #reason) equals: reason.
	before do: [ :each | self assert: (self sourceForSelector: each key) equals: each value ]
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> classSideSourceForSelector: aSelector [

	^ (self targetClass classSide compiledMethodAt: aSelector) sourceCode
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> previewArgumentsForRule: aRule [

	^ {
		  (#rules -> { aRule }).
		  (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> restoreFixtureMethods [

	self ensureMethodSource: 'previewTarget ^ self oldValue' protocol: 'tests' on: self targetClass.
	self ensureMethodSource: 'untouchedTarget ^ self otherValue' protocol: 'tests' on: self targetClass.
	self ensureMethodSource: 'sideTarget ^ self oldSideValue' protocol: 'tests' on: self targetClass.
	self ensureMethodSource: 'sideTarget ^ self oldSideValue' protocol: 'tests' on: self targetClass classSide
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> rewriteRuleFrom: aMatchPattern to: aReplacementPattern [

	^ {
		  (#match -> aMatchPattern).
		  (#replacement -> aReplacementPattern) } asDictionary
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> secondaryTargetClassName [

	^ 'MCPToolRewriteMethodsATarget'
]

{ #category : 'running' }
MCPToolRewriteMethodsTest >> setUp [

	super setUp.
	self removeClassNamed: self targetClassName.
	self removeClassNamed: self secondaryTargetClassName.
	self
		createClassNamed: self targetClassName
		superclassName: 'Object'
		slots: #(  )
		classSlots: #(  ).
	self restoreFixtureMethods
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> sourceForSelector: aSelector [

	^ (self targetClass compiledMethodAt: aSelector) sourceCode
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> sourceOf: aSource rewrittenWith: rules [
	"The source the rules make of the method wrapTarget:, without its layout. They can rewrite the other methods of the class too."

	| changed data result |
	self ensureMethodSource: aSource protocol: 'tests' on: self targetClass.
	result := self callToolWith: {
			          (#rules -> rules).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
			          (#confirm -> true) } asDictionary.
	data := self dataFrom: result.
	changed := (data at: #changes) collect: [ :each | each at: #selector ] as: Array.
	self assertCollection: changed includesAll: #( 'wrapTarget:' ).
	^ (self sourceForSelector: #wrapTarget:) substrings joinUsing: ' '
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> targetClass [

	^ self classNamed: self targetClassName
]

{ #category : 'private' }
MCPToolRewriteMethodsTest >> targetClassName [

	^ 'MCPToolRewriteMethodsTestTarget'
]

{ #category : 'running' }
MCPToolRewriteMethodsTest >> tearDown [

	self removeClassNamed: self secondaryTargetClassName.
	self removeClassNamed: self targetClassName.
	super tearDown
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testAChangeNamesItsMethodAlone [
	"A rewrite moves no method out of its package or protocol."

	| change |
	change := ((self dataFrom:
		            (self callToolWith: (self applyArgumentsForRule: (self rewriteRuleFrom: 'self oldValue' to: 'self newValue')))) at:
		           #changes) first.
	self assertCollection: change keys hasSameElements: #( class side selector )
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testAPreviewHoldsAPageAndSaysWhereTheNextStarts [

	| data result rule |
	self addMethodsOneMoreThanAPage.
	rule := self rewriteRuleFrom: 'self pageOldValue' to: 'self pageNewValue'.
	result := self callToolWith: (self previewArgumentsForRule: rule).
	data := self dataFrom: result.
	self assert: (data at: #changeCount) equals: 21.
	self assert: (data at: #changes) size equals: 20.
	self assert: (data at: #nextOffset) equals: 20.
	self
		assert: (self summaryFrom: result)
		equals: ('Previewed 20 of 21 method rewrite changes in {1}. Next page: offset 20.' format: { self targetClassName }).
	data := self dataFrom: (self callToolWith: ((self previewArgumentsForRule: rule)
				          at: #offset put: 20;
				          yourself)).
	self assert: (data at: #changes) size equals: 1.
	self deny: (data includesKey: #nextOffset)
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testAPreviewRepeatsTheScopeUnderTheKeysTheCallUsed [
	"The report says the scope back as the call gave it, never under an internal label such as hierarchyClasses."

	| data result |
	result := self callToolWith: {
			          (#rules -> { (self rewriteRuleFrom: 'self oldValue' to: 'self newValue') }).
			          (#scope -> {
				           (#hierarchyOf -> { self targetClassName }).
				           (#subclassesOf -> { self targetClassName }) } asDictionary) } asDictionary.
	data := self dataFrom: result.
	self assert: ((data at: #scope) at: #hierarchyOf) equals: { self targetClassName }.
	self assert: ((data at: #scope) at: #subclassesOf) equals: { self targetClassName }.
	#( 'hierarchyClasses' 'subclassClasses' 'parentClasses' ) do: [ :each |
		self deny: ((self textFrom: result) includesSubstring: each) ]
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testARewriteCanStallAfterMakingProgress [

	self
		assertRefuses: {
				(self rewriteRuleFrom: 'self oldValue' to: 'self newValue').
				(self rewriteRuleFrom: 'self newValue' to: 'self newValue') }
		after: 2
		because: 'unchangedSource'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testARuleAnotherOneAbsorbsSettlesInNestedPlaces [
	"Each place inside another one waits for the passes of the places around it. The rule that holds its match then matches in many passes, and still leaves nothing in the end."

	{
		{ 'foo'. '`@a foo'. '`@a bar'. '`@a bar'. '`@a bar baz'. '`@a bar baz'. '`@a qux'. 'qux' }.
		{ 'start'. '`@a foo'. '`@a foo tmp'. '`@a start'. '`@a foo'. '`@a foo tmp'. '`@a done'. 'done' } } do: [ :each |
			| nested |
			nested := [ :selector | 'wrapTarget: aValue ^ aValue' , (String new: 12 withAll: $.) copyReplaceAll: '.' with: ' ' , selector ].
			self
				assert: (self sourceOf: (nested value: each first) rewrittenWith: {
							 (self rewriteRuleFrom: (each at: 2) to: (each at: 3)).
							 (self rewriteRuleFrom: (each at: 4) to: (each at: 5)).
							 (self rewriteRuleFrom: (each at: 6) to: (each at: 7)) })
				equals: (nested value: each last) ]
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testARuleAnotherOneAbsorbsStillSettles [
	"The first rule holds its match, but the last one takes what it leaves, so the call settles by passes as it did."

	self
		assert: (self sourceOf: 'wrapTarget: aValue ^ aValue foo' rewrittenWith: {
					 (self rewriteRuleFrom: '`@a bar' to: '`@a bar baz').
					 (self rewriteRuleFrom: '`@a foo' to: '`@a bar').
					 (self rewriteRuleFrom: '`@a bar baz' to: '`@a qux') })
		equals: 'wrapTarget: aValue ^ aValue qux'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testARuleAnotherOneDropsStillSettles [
	"The last rule matches nothing of what the first one leaves, but drops the code that holds it one pass later."

	self
		assert: (self sourceOf: 'wrapTarget: aValue ^ aValue start + aValue foo' rewrittenWith: {
					 (self rewriteRuleFrom: '`@a foo' to: '`@a foo bar').
					 (self rewriteRuleFrom: '`@a start' to: '`@a stop').
					 (self rewriteRuleFrom: '`@a stop + `@b' to: '`@a') })
		equals: 'wrapTarget: aValue ^ aValue'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testARuleClassThatNamesNoRuleIsSaidByTheLookup [
	"A misspelt rule suggests rewrite rules, under a code of its own rather than a missing class's."

	| error result |
	result := self callToolWith: {
			          (#ruleClasses -> #( 'MCPDetectIfFoundRul' )).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary.
	error := self errorFrom: result.
	self assert: (result at: #isError).
	self assert: (error at: #errorCode) equals: 'RewriteRuleNotFound'.
	self assert: (error at: #ruleClass) equals: 'MCPDetectIfFoundRul'.
	self assert: ((error at: #message) beginsWith: 'Rewrite rule MCPDetectIfFoundRul does not exist. Did you mean: ').
	self assert: ((error at: #suggestions) includes: MCPDetectIfFoundRule name).
	result := self callToolWith: {
			          (#ruleClasses -> #( 'Transcript' )).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary.
	error := self errorFrom: result.
	self assert: (error at: #errorCode) equals: 'NotAClass'.
	self assert: (error at: #message) equals: 'Transcript is a global variable, not a rewrite rule.'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testAnApplyNamesTheFirstPageAndCountsTheRest [
	"An apply cannot be repeated for a next page: everything it changed is changed already."

	| data result |
	self addMethodsOneMoreThanAPage.
	result := self callToolWith: (self applyArgumentsForRule: (self rewriteRuleFrom: 'self pageOldValue' to: 'self pageNewValue')).
	data := self dataFrom: result.
	self assert: (data at: #appliedCount) equals: 21.
	self assert: (data at: #changes) size equals: 20.
	self deny: (data includesKey: #nextOffset).
	self
		assert: (self summaryFrom: result)
		equals: ('Applied 21 method rewrite changes in {1}, naming the first 20.' format: { self targetClassName }).
	self assert: ((self sourceForSelector: #pageProbe21) includesSubstring: 'pageNewValue')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testAnotherRuleDoesNotRefuseACascadeLeftAlone [
	"The rule that wraps matches the cascade and changes nothing in it, which is no reason to refuse the rest."

	| before |
	self ensureMethodSource: 'cascadeTarget: aValue aValue foo; bar' protocol: 'tests' on: self targetClass.
	before := self sourceForSelector: #cascadeTarget:.
	self
		assert: (self sourceOf: 'wrapTarget: aValue ^ aValue foo' rewrittenWith: {
					 (self rewriteRuleFrom: '`@a foo' to: '[ `@a foo ] value').
					 (self rewriteRuleFrom: '`@a zork' to: '`@a zork2') })
		equals: 'wrapTarget: aValue ^ [ aValue foo ] value'.
	self assert: (self sourceForSelector: #cascadeTarget:) equals: before
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testApplyMutatesMethodInOneCall [

	| data result rule |
	rule := self rewriteRuleFrom: 'self oldValue' to: 'self newValue'.
	result := self callToolWith: (self applyArgumentsForRule: rule).
	data := self dataFrom: result.
	self assert: (data at: #apply).
	self assert: (data at: #changeCount) equals: 1.
	self assert: (data at: #appliedCount) equals: 1.
	self assert: ((self sourceForSelector: #previewTarget) includesSubstring: 'newValue')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testApplyOmitsTheSourcesAPreviewCarries [

	| applied change previewed rule |
	rule := self rewriteRuleFrom: 'self oldValue' to: 'self newValue'.
	previewed := (self dataFrom: (self callToolWith: (self previewArgumentsForRule: rule))) at: #changes.
	self assert: ((previewed first) includesKey: #oldSource).
	self assert: ((previewed first) includesKey: #newSource).
	applied := (self dataFrom: (self callToolWith: (self applyArgumentsForRule: rule))) at: #changes.
	change := applied first.
	self deny: (change includesKey: #oldSource).
	self deny: (change includesKey: #newSource)
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testApplyRefusesAScopeThatNamesNothing [

	| error result rule |
	rule := self rewriteRuleFrom: 'self oldValue' to: 'self newValue'.
	result := self callToolWith: {
			          (#rules -> { rule }).
			          (#scope -> Dictionary new).
			          (#confirm -> true) } asDictionary.
	error := self errorFrom: result.
	self assert: (result at: #isError).
	self assert: (error at: #errorCode) equals: 'RewriteApplyRequiresExplicitScope'.
	self assert: ((self sourceForSelector: #previewTarget) includesSubstring: 'oldValue')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testCascadedLoopsLeaveOtherRewritesAvailable [

	| arguments groups changes |
	#( 'mapped ^ (#(1 2) select: #odd) collect: [ :x | x ]; yourself' 'iterated (#(1 2) select: #odd) do: [ :x | x ]; yourself'
	   'plain ^ (#(1 2) select: #odd) collect: [ :x | x squared ]' ) do: [ :source |
		self ensureMethodSource: source protocol: 'tests' on: self targetClass ].
	arguments := {
		             (#ruleClasses -> #( 'MCPFilterThenCollectRule' 'MCPCollectionThenDoRule' )).
		             (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary.
	groups := (self dataFrom: (self callToolNamed: 'critique_run' withArguments: arguments)) at: #rules.
	self assert: groups size equals: 1.
	self assert: (groups first at: #hits) size equals: 1.
	changes := (self dataFrom: (self callToolWith: arguments)) at: #changes.
	self assert: (changes collect: [ :each | each at: #selector ]) equals: #( 'plain' )
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testClassSideScopeRewritesOnlyClassSideMethod [

	| change data result rule |
	rule := self rewriteRuleFrom: 'self oldSideValue' to: 'self newSideValue'.
	result := self callToolWith: {
			          (#rules -> { rule }).
			          (#scope -> {
				           (#classes -> { self targetClassName }).
				           (#side -> 'class') } asDictionary) } asDictionary.
	data := self dataFrom: result.
	change := (data at: #changes) first.
	self assert: (data at: #changeCount) equals: 1.
	self assert: (change at: #side) equals: 'class'.
	self assert: (change at: #selector) equals: 'sideTarget'.
	self assert: ((change at: #newSource) includesSubstring: 'newSideValue').
	self assert: ((self sourceForSelector: #sideTarget) includesSubstring: 'oldSideValue').
	self assert: ((self classSideSourceForSelector: #sideTarget) includesSubstring: 'oldSideValue')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testCollectConversionKeepsTheIntermediateSet [

	| source data |
	source := 'keys: found ^ (found collect: [ :e | e key ]) asArray'.
	self ensureMethodSource: source protocol: 'tests' on: self targetClass.
	source := self sourceForSelector: #keys:.
	self ensureMethodSource: 'values ^ (#(1 2) collect: [ :e | e odd ]) asOrderedCollection' protocol: 'tests' on: self targetClass.
	data := self dataFrom: (self callToolWith: {
				         (#ruleClasses -> { MCPCollectConversionRule name }).
				         (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
				         (#confirm -> true) } asDictionary).
	self assert: (self targetClass new keys: (Set with: #bad -> 1 with: #bad -> 2)) equals: #( bad ).
	self assert: (self targetClass new keys: (Bag with: #bad -> 1 with: #bad -> 2)) equals: #( bad bad ).
	self assert: (self sourceForSelector: #keys:) equals: source.
	self assert: (data at: #appliedCount) equals: 1.
	self assert: ((self sourceForSelector: #values) includesSubstring: 'as: OrderedCollection')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testCollectConversionLeavesHashingUntilAfterTheBlock [

	| changes |
	self
		ensureMethodSource: 'keys | key | key := OrderedCollection new. ^ (#(1 2) collect: [ :e | key add: e. key ]) asSet'
		protocol: 'tests'
		on: self targetClass.
	changes := (self dataFrom: (self callToolWith: {
				             (#ruleClasses -> { MCPCollectConversionRule name }).
				             (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary)) at: #changes.
	self assertEmpty: changes
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testCollectionCascadesKeepTheirSharedReceiver [

	| data |
	#( 'converted ^ (#(1 2) collect: #odd) asArray; first' 'sizeAfter ^ (#(1 2) select: #odd) size; last'
	   'sorted ^ #(2 1) asSortedCollection asArray; first' 'log | log | log := OrderedCollection new. (#(1 2) select: [ :e | log add: e. e odd ]) do: [ :e | log add: e ]; size. ^ log asArray' )
		do: [ :source | self ensureMethodSource: source protocol: 'tests' on: self targetClass ].
	data := self dataFrom: (self callToolWith: {
				         (#ruleClasses -> #( 'MCPCollectConversionRule' 'MCPSelectSizeCountRule' 'MCPSortedCollectionConversionRule' )).
				         (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
				         (#confirm -> true) } asDictionary).
	self assert: self targetClass new converted.
	self assert: self targetClass new sizeAfter equals: 1.
	self assert: self targetClass new sorted equals: 1.
	self assert: self targetClass new log equals: #( 1 2 1 ).
	self assert: (data at: #appliedCount) equals: 0
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testCollectionConversionRespectsLocalClassNames [

	| data |
	#( 'shadow: Array ^ (#(1 1) collect: #odd) asArray' 'ordered ^ [:OrderedCollection | (#(1 1) collect: #odd) asOrderedCollection]'
	   'unique: Set ^ (#(1 1) collect: [ :e | 1 ]) asSet' 'counted: Bag ^ (#(1 1) collect: [ :e | 1 ]) asBag'
	   'flat: Array ^ (#(1 1) flatCollect: [:e | {e}]) asArray' 'flatOrdered: OrderedCollection ^ (#(1 1) flatCollect: [:e | {e}]) asOrderedCollection'
	   'plain ^ (#(1 1) collect: #odd) asArray' ) do: [ :source |
		self ensureMethodSource: source protocol: 'tests' on: self targetClass ].
	data := self dataFrom: (self callToolWith: {
				         (#ruleClasses -> { MCPCollectConversionRule name }).
				         (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
				         (#confirm -> true) } asDictionary).
	self assert: (self targetClass new shadow: Set) equals: #( true true ).
	self assert: ((data at: #changes) collect: [ :each | each at: #selector ]) equals: #( 'plain' )
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testCollectionRulesLeaveUncertainResultsAlone [

	| changes |
	#( 'unknown: items ^ (items select: #odd) size' 'ordered ^ #(2 1) asOrderedCollection asSortedCollection asArray'
	   'sorted: log ^ (#(3 1 4 2) asSortedCollection: [ :a :b | log add: a. a <= b ]) asArray'
	   'filtered: log ^ (#(1 2) select: [ :e | log add: e. true ]) collect: [ :e | log add: e ]'
	   'returned: log ^ (#(1 2) select: [ :e | e odd ]) do: [ :e | log add: e ]'
	   'used: log | result | result := (#(1 2) reject: [ :e | e odd ]) do: [ :e | log add: e ]. ^ result size'
	   'interleaved: log (#(1 2) collect: [ :e | log add: e. 1 ]) do: [ :e | log add: e ]'
	   'repeated: log (#(1 2) asSet collect: [ :e | 1 ]) do: [ :e | log add: e ]'
	   'grouped ^ (#(1 2 3) asBag flatCollect: [ :e | { e. 1 } ]) asArray'
	   'unique ^ (#(1 2) asSet collect: [ :e | 1 ]) asBag' ) do: [ :source |
		self ensureMethodSource: source protocol: 'tests' on: self targetClass ].
	changes := (self dataFrom: (self callToolWith: {
				             (#ruleClasses
				              -> #( 'MCPCollectConversionRule' 'MCPFilterThenCollectRule' 'MCPCollectionThenDoRule' 'MCPSelectSizeCountRule'
					                 'MCPSortedCollectionConversionRule' )).
				             (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary)) at: #changes.
	self assertEmpty: changes
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testConfirmationWritesThePreviewEvenWithACachedTree [
	"Keep the original layout distinct from a formatted copy of the whole method."

	| proposed rule source |
	source := 'previewTarget ^ self oldValue'.
	self targetClass compile: source classified: 'tests'.
	rule := self rewriteRuleFrom: 'self oldValue' to: 'self newValue'.
	proposed := ((self dataFrom: (self callToolWith: (self previewArgumentsForRule: rule))) at: #changes) first at: #newSource.
	self assert: (self sourceForSelector: #previewTarget) equals: source.
	self dataFrom: (self callToolWith: (self applyArgumentsForRule: rule)).
	self assert: (self sourceForSelector: #previewTarget) equals: proposed
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testDenyOfIsEmptyIsLeftAsItIs [
	"denyEmpty: asks isNotEmpty before Pharo 12 and isEmpty from Pharo 12 on, so an object answering only isEmpty, as many do, fails it on some Pharo."

	self ensureMethodSource: 'probe: aTest aTest deny: aTest items isEmpty' protocol: 'tests' on: self targetClass.
	self assertEmpty: ((self dataFrom: (self callToolWith: {
					   (#ruleClasses -> { MCPCollectionAssertionRule name }).
					   (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary)) at: #changes)
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testIdentityAlongsideAChangeRefusesBoth [

	self
		assertRefuses: {
				(self rewriteRuleFrom: 'self oldValue' to: 'self newValue').
				(self rewriteRuleFrom: 'self otherValue' to: 'self otherValue') }
		after: 1
		because: 'unchangedSource'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testInvalidLhsPatternReportsRuleDiagnostics [

	| error result validRule |
	validRule := self rewriteRuleFrom: 'self otherValue' to: 'self sameValue'.
	result := self callToolWith: {
			          (#rules -> {
				           validRule.
				           {
					           (#name -> 'broken-match').
					           (#match -> 'self +').
					           (#replacement -> 'self newValue').
					           (#isForMethod -> false) } asDictionary }).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary.
	error := self errorFrom: result.
	self assert: (result at: #isError).
	self assert: (error at: #errorCode) equals: 'RewriteRuleInvalidPattern'.
	self assert: (error at: #ruleIndex) equals: 2.
	self assert: (error at: #ruleName) equals: 'broken-match'.
	self assert: (error at: #match) equals: 'self +'.
	self assert: (error at: #replacement) equals: 'self newValue'.
	self deny: (error at: #isForMethod).
	self assert: (error includesKey: #backendErrorClass).
	self assert: (error includesKey: #backendMessage)
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testInvalidRhsPatternReportsRuleDiagnostics [

	| error result |
	result := self callToolWith: {
			          (#rules -> { {
				           (#name -> 'broken-replacement').
				           (#match -> 'self oldValue').
				           (#replacement -> 'self +').
				           (#isForMethod -> false) } asDictionary }).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary.
	error := self errorFrom: result.
	self assert: (result at: #isError).
	self assert: (error at: #errorCode) equals: 'RewriteRuleInvalidPattern'.
	self assert: (error at: #ruleIndex) equals: 1.
	self assert: (error at: #ruleName) equals: 'broken-replacement'.
	self assert: (error at: #match) equals: 'self oldValue'.
	self assert: (error at: #replacement) equals: 'self +'.
	self deny: (error at: #isForMethod).
	self assert: (error includesKey: #backendErrorClass).
	self assert: (error includesKey: #backendMessage)
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testMissingClassScopeRejectsRewriteBeforePartialPreview [

	| error result rule suggestions |
	rule := self rewriteRuleFrom: 'self oldValue' to: 'self newValue'.
	result := self callToolWith: {
			          (#rules -> { rule }).
			          (#scope -> { (#classes -> {
				            self targetClassName.
				            'MCPDefinitelyMissingRewriteClass' }) } asDictionary) } asDictionary.
	error := self errorFrom: result.
	suggestions := error at: #suggestions.
	self assert: (result at: #isError).
	self assert: (error at: #errorCode) equals: 'ClassNotFound'.
	self assert: (error at: #class) equals: 'MCPDefinitelyMissingRewriteClass'.
	self assert: (error at: #scope) equals: 'scope.classes'.
	self assert: ((error at: #message) beginsWith: 'Class MCPDefinitelyMissingRewriteClass, in scope.classes, does not exist.').
	self assert: suggestions size <= 5.
	self assert: ((error at: #message) includesSubstring: 'Did you mean:').
	self assert: ((self sourceForSelector: #previewTarget) includesSubstring: 'oldValue')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testNamingARuleClassBringsEveryOneOfItsRewrites [
	"A rule holds several matchers, and naming it stands for all of them rather than for the first."

	| changes |
	self
		ensureMethodSource:
		'foundTarget: aCollection (aCollection detect: [ :each | each odd ] ifNone: [ nil ]) ifNotNil: [ :found | found printString ]'
		protocol: 'tests'
		on: self targetClass.
	self
		ensureMethodSource:
		'foundOrNoneTarget: aCollection ^ (aCollection detect: [ :each | each odd ] ifNone: [ nil ]) ifNil: [ 0 ] ifNotNil: [ :found | found ]'
		protocol: 'tests'
		on: self targetClass.
	changes := (self dataFrom: (self callToolWith: {
				             (#ruleClasses -> { MCPDetectIfFoundRule name }).
				             (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary)) at: #changes.
	self
		assert: (changes collect: [ :each | each at: #selector ] as: Set)
		equals: (Set with: 'foundTarget:' with: 'foundOrNoneTarget:').
	changes do: [ :each | self assert: ((each at: #newSource) includesSubstring: 'ifFound:') ]
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testNamingARuleClassKeepsItsConditions [
	"A rule that leaves some matches alone says so in its pattern, so applying it leaves them alone too."

	| changes |
	self ensureMethodSource: 'classReceiverTarget ^ OrderedCollection notEmpty' protocol: 'tests' on: self targetClass.
	self ensureMethodSource: 'collectionReceiverTarget: aCollection ^ aCollection notEmpty' protocol: 'tests' on: self targetClass.
	changes := (self dataFrom: (self callToolWith: {
				             (#ruleClasses -> { MCPIsNotEmptyRule name }).
				             (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary)) at: #changes.
	self assert: (changes collect: [ :each | each at: #selector ] as: Array) equals: #( 'collectionReceiverTarget:' )
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testNamingARuleThatIsNotMCPsOwn [
	"The rules worth applying are not only the ones MCP wrote."

	| changes |
	self ensureMethodSource: 'equalNilTarget: anObject ^ anObject = nil' protocol: 'tests' on: self targetClass.
	changes := (self dataFrom: (self callToolWith: {
				             (#ruleClasses -> #( 'ReEqualNilRule' )).
				             (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary)) at: #changes.
	self assert: (changes collect: [ :each | each at: #selector ] as: Array) equals: #( 'equalNilTarget:' ).
	self assert: ((changes first at: #newSource) includesSubstring: 'isNil')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testPreviewChangesAreSortedByClassNameClassSideAndSelector [

	| changes data result rule secondaryClass triples |
	self
		createClassNamed: self secondaryTargetClassName
		superclassName: 'Object'
		slots: #(  )
		classSlots: #(  ).
	secondaryClass := self classNamed: self secondaryTargetClassName.
	self ensureMethodSource: 'betaTarget ^ self oldValue' protocol: 'tests' on: secondaryClass.
	self ensureMethodSource: 'alphaTarget ^ self oldValue' protocol: 'tests' on: secondaryClass classSide.
	self ensureMethodSource: 'zetaTarget ^ self oldValue' protocol: 'tests' on: self targetClass.
	self ensureMethodSource: 'alphaTarget ^ self oldValue' protocol: 'tests' on: self targetClass classSide.
	rule := self rewriteRuleFrom: 'self oldValue' to: 'self newValue'.
	result := self callToolWith: {
			          (#rules -> { rule }).
			          (#scope -> { (#classes -> {
				            self targetClassName.
				            self secondaryTargetClassName }) } asDictionary) } asDictionary.
	data := self dataFrom: result.
	changes := data at: #changes.
	triples := changes collect: [ :each |
			           {
				           (each at: #class).
				           ((each at: #side ifAbsent: [ 'instance' ]) = 'class').
				           (each at: #selector) } ].
	self assert: triples asArray equals: {
			{
				self secondaryTargetClassName.
				false.
				'betaTarget' }.
			{
				self secondaryTargetClassName.
				true.
				'alphaTarget' }.
			{
				self targetClassName.
				false.
				'previewTarget' }.
			{
				self targetClassName.
				false.
				'zetaTarget' }.
			{
				self targetClassName.
				true.
				'alphaTarget' } }
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testPreviewNamesItsScopeOnceAndDoesNotEchoIt [
	"The summary says where the rewrite looked, as a search does, and the text does not repeat the request's scope under its internal names; the data keeps it."

	| result rule text |
	rule := self rewriteRuleFrom: 'self oldValue' to: 'self newValue'.
	result := self callToolWith: (self previewArgumentsForRule: rule).
	text := (result at: #content) first at: #text.
	self assert: (self summaryFrom: result) equals: ('Previewed 1 method rewrite change in {1}.' format: { self targetClassName }).
	self deny: (text includesSubstring: 'scope').
	self deny: (text includesSubstring: 'hierarchyClasses').
	self assert: ((self dataFrom: result) includesKey: #scope).
	result := self callToolWith: {
			          (#rules -> { (self rewriteRuleFrom: 'self oldSideValue' to: 'self newSideValue') }).
			          (#scope -> {
				           (#classes -> { self targetClassName }).
				           (#side -> 'class') } asDictionary) } asDictionary.
	self
		assert: (self summaryFrom: result)
		equals: ('Previewed 1 method rewrite change in {1}, class side.' format: { self targetClassName })
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testPreviewReturnsChangesWithoutMutatingMethod [

	| change data result rule |
	rule := self rewriteRuleFrom: 'self oldValue' to: 'self newValue'.
	result := self callToolWith: (self previewArgumentsForRule: rule).
	data := self dataFrom: result.
	change := (data at: #changes) first.
	self deny: (data at: #apply).
	self assert: (data at: #changeCount) equals: 1.
	self assert: (data at: #appliedCount) equals: 0.
	self assert: (change at: #class) equals: self targetClassName.
	self assert: (change at: #side) equals: 'instance'.
	self assert: (change at: #selector) equals: 'previewTarget'.
	self assert: ((change at: #oldSource) includesSubstring: 'oldValue').
	self assert: ((change at: #newSource) includesSubstring: 'newValue').
	self assert: ((self sourceForSelector: #previewTarget) includesSubstring: 'oldValue')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRedundantParenthesesDoNotProgress [

	| expression |
	expression := 'matched + 1 * aStep + origin'.
	self
		ensureMethodSource: 'step: matched by: aStep from: origin ^ matched + 1 * aStep + origin'
		protocol: 'tests'
		on: self targetClass.
	self
		assertRefuses: { (self rewriteRuleFrom: expression to: '(matched + 1) * aStep + origin') }
		after: 1
		because: 'unchangedSource'.
	self assertRefuses: { (self rewriteRuleFrom: 'self oldValue' to: '(self oldValue)') } after: 1 because: 'unchangedSource'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteCycleIsRefused [

	self
		assertRefuses: {
				(self rewriteRuleFrom: 'self oldValue' to: 'self newValue').
				(self rewriteRuleFrom: 'self newValue' to: 'self oldValue') }
		after: 2
		because: 'cycle'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteLeavesAMethodInstalledFromATraitToItsOrigin [

	| data result |
	result := self callToolWith: {
			          (#rules -> { (self rewriteRuleFrom: '''from the trait''' to: '''rewritten''') }).
			          (#scope -> { (#classes -> #( 'MCPToolMethodSearchTraitUser' 'MCPToolMethodSearchTraitOtherUser' )) } asDictionary) }
			          asDictionary.
	data := self dataFrom: result.
	self assert: (data at: #changeCount) equals: 0.
	self assert: (data at: #skippedTraitMethods) asArray equals: #( 'TMCPToolMethodSearchFixture>>mcpTraitFixtureValue' ).
	self assert: ((self summaryFrom: result) includesSubstring: 'Skipped 1 method installed from a trait.').
	self assert: MCPToolMethodSearchTraitUser new mcpTraitFixtureValue equals: 'from the trait'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteMethodsIsMethodScopedCommandTool [

	self assert: MCPToolRewriteMethods superclass equals: MCPTool.
	self assert: (MCPToolRewriteMethods traits includes: TMCPMethodTool)
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteOfAMethodThatKeepsItsMatchHappensOnce [

	| rule |
	rule := self
		        rewriteRuleFrom: 'wrapTarget: `arg | `@temps | `@.statements'
		        to: 'wrapTarget: `arg | `@temps | self before. `@.statements'.
	rule at: #isForMethod put: true.
	self
		assert: (self sourceOf: 'wrapTarget: aValue ^ aValue foo' rewrittenWith: { rule })
		equals: 'wrapTarget: aValue self before. ^ aValue foo'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteOfAPlaceInsideAnotherRewritesBoth [

	self
		assert: (self
				 sourceOf: 'wrapTarget: aValue ^ aValue foo foo + (self bar: aValue foo)'
				 rewrittenWith: { (self rewriteRuleFrom: '`@a foo' to: '[ `@a foo ] value') })
		equals: 'wrapTarget: aValue ^ [ [ aValue foo ] value foo ] value + (self bar: [ aValue foo ] value)'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteOfOneVariableLeavesNamesAlone [
	"A name that is declared or assigned cannot become an expression."

	self
		assert: (self
				 sourceOf: 'wrapTarget: aValue | x | x := aValue. ^ x bar: [ :y | y ]'
				 rewrittenWith: { (self rewriteRuleFrom: '`x' to: '`x value') })
		equals: 'wrapTarget: aValue | x | x := aValue value. ^ x value bar: [ :y | y value ]'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteOfOneVariableThatKeepsItsMatchEnds [
	"The variable stands for the whole match, so what it stands for holds the same match again."

	{
		{ '`#l'. '`#l value'. '^ 3 value + #( 4 5 ) value + aValue' }.
		{ '`x'. '`x value'. '^ 3 + #( 4 5 ) + aValue value' }.
		{ '`@a'. '[ `@a ] value'. '^ [ [ [ 3 ] value + [ #( 4 5 ) ] value ] value + [ aValue ] value ] value' } } do: [ :each |
			self
				assert:
				(self
					 sourceOf: 'wrapTarget: aValue ^ 3 + #( 4 5 ) + aValue'
					 rewrittenWith: { (self rewriteRuleFrom: each first to: each second) })
				equals: 'wrapTarget: aValue ' , each third ]
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteSkipsNothingWhenTheTraitItselfIsInScope [

	| data result |
	result := self callToolWith: {
			          (#rules -> { (self rewriteRuleFrom: '''from the trait''' to: '''rewritten''') }).
			          (#scope -> { (#classes -> #( 'MCPToolMethodSearchTraitUser' 'TMCPToolMethodSearchFixture' )) } asDictionary) }
			          asDictionary.
	data := self dataFrom: result.
	self assert: (data at: #changeCount) equals: 1.
	self assert: ((data at: #changes) first at: #class) equals: 'TMCPToolMethodSearchFixture'.
	self deny: (data includesKey: #skippedTraitMethods)
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteThatDoublesItsMatchEnds [
	"The source would double at each pass, and the pass limit would never be reached."

	| rule |
	rule := self rewriteRuleFrom: '`@a foo' to: '`@a foo ifNil: [ `@a foo ]'.
	self
		assert: (self sourceOf: 'wrapTarget: aValue ^ aValue foo' rewrittenWith: { rule })
		equals: 'wrapTarget: aValue ^ aValue foo ifNil: [ aValue foo ]'.
	self
		assert: (self sourceOf: 'wrapTarget: aValue ^ aValue foo + aValue old' rewrittenWith: {
					 rule.
					 (self rewriteRuleFrom: '`@a old' to: '`@a new') })
		equals: 'wrapTarget: aValue ^ (aValue foo ifNil: [ aValue foo ]) + aValue new'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteThatDoublesNestedPlacesIsRefused [
	"Each place holds the one before, so each doubles what the one before produced."

	| error result |
	self
		ensureMethodSource: (String streamContents: [ :stream |
					 stream nextPutAll: 'wrapTarget: aValue ^ aValue'.
					 40 timesRepeat: [ stream nextPutAll: ' foo' ] ])
		protocol: 'tests'
		on: self targetClass.
	result := self callToolWith: {
			          (#rules -> { (self rewriteRuleFrom: '`@a foo' to: '`@a foo ifNil: [ `@a foo ]') }).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary.
	error := self errorFrom: result.
	self assert: (error at: #errorCode) equals: 'RewriteDoesNotSettle'.
	self assert: (error at: #reason) equals: 'size'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteThatKeepsItsMatchLeavesACascadeAndSaysSo [
	"[ self foo ] value; bar would send bar to the block."

	| before data result |
	self ensureMethodSource: 'cascadeTarget: aValue aValue foo; bar' protocol: 'tests' on: self targetClass.
	self ensureMethodSource: 'wrapTarget: aValue ^ aValue foo' protocol: 'tests' on: self targetClass.
	before := self sourceForSelector: #cascadeTarget:.
	result := self callToolWith: {
			          (#rules -> { (self rewriteRuleFrom: '`@a foo' to: '[ `@a foo ] value') }).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
			          (#confirm -> true) } asDictionary.
	data := self dataFrom: result.
	self assert: ((data at: #changes) collect: [ :each | each at: #selector ] as: Array) equals: #( 'wrapTarget:' ).
	self assert: (data at: #skippedCascadeMethods) asArray equals: { (self targetClassName , '>>cascadeTarget:') }.
	self assert: ((self summaryFrom: result) includesSubstring: 'Left cascades as they are in 1 method').
	self assert: (self sourceForSelector: #cascadeTarget:) equals: before
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteThatKeepsItsMatchRewritesEachPlaceOnce [
	"A replacement holding its own match would grow forever, so each place of the source is rewritten once."

	self
		assert: (self
				 sourceOf: 'wrapTarget: aValue ^ aValue foo'
				 rewrittenWith: { (self rewriteRuleFrom: '`@a foo' to: '[ `@a foo ] onErrorDo: [ nil ]') })
		equals: 'wrapTarget: aValue ^ [ aValue foo ] onErrorDo: [ nil ]'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewriteThatKeepsItsMatchRewritesTheMessagesOfACascade [
	"The replacement is a message to the same receiver, so the cascade can hold it. The messages share the receiver, which is rewritten once."

	| rule |
	rule := self rewriteRuleFrom: '`@r show: `@a' to: '`@r show: `@a asString'.
	self
		assert: (self sourceOf: 'wrapTarget: aValue aValue show: 1; cr; show: (aValue show: 2)' rewrittenWith: { rule })
		equals: 'wrapTarget: aValue aValue show: 1 asString; cr; show: (aValue show: 2 asString) asString'.
	self
		assert: (self sourceOf: 'wrapTarget: aValue (aValue show: 1) bar; show: 2; show: 3' rewrittenWith: { rule })
		equals: 'wrapTarget: aValue (aValue show: 1 asString) bar; show: 2 asString; show: 3 asString'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRewritesThatFeedEachOtherAreRefused [
	"Neither replacement holds its own match, but each holds the other's."

	self
		assertRefuses: {
				(self rewriteRuleFrom: 'self oldValue' to: 'self newValue + 1').
				(self rewriteRuleFrom: 'self newValue' to: 'self oldValue + 1') }
		after: MCPSettlingRewriter new passLimit
		because: 'passLimit'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRuleChainsACascadeOfAnyLength [
	"No pattern can say 'a cascade of any length', so the rule says it in a pattern block and computes the chain. Fourteen writes is past anything a pattern per length would have reached."

	| source |
	self
		ensureMethodSource:
		'cascadeTarget: aStream aStream << 1; << 2; << 3; << 4; << 5; << 6; << 7; << 8; << 9; << 10; << 11; << 12; << 13; << 14'
		protocol: 'tests'
		on: self targetClass.
	self dataFrom: (self callToolWith: {
				 (#ruleClasses -> { MCPStreamWriteCascadeRule name }).
				 (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
				 (#confirm -> true) } asDictionary).
	source := self sourceForSelector: #cascadeTarget:.
	self deny: (source includesSubstring: ';').
	self assert: (source allRangesOfSubstring: '<<') size equals: 14
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRuleClassWithoutPatternsIsRejected [

	| error result |
	result := self callToolWith: {
			          (#ruleClasses -> #( 'Object' )).
			          (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary.
	error := self errorFrom: result.
	self assert: (result at: #isError).
	self assert: ((error at: #message) includesSubstring: 'ReNodeRewriteRule')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRuleClassesRewriteToWhatTheyRecommend [
	"Each rule is handed over whole, conditions included."

	{
		{
			MCPDenyRule.
			'probe: aTest aTest assert: aTest isEmpty not'.
			'aTest deny: aTest isEmpty' }.
		{
			MCPLiftCommonSendRule.
			'probe: aBoolean aBoolean ifTrue: [ self inform: ''yes'' ] ifFalse: [ self inform: ''no'' ]'.
			'self inform: (aBoolean' }.
		{
			MCPLiftCommonSendRule.
			'probe: aBoolean aBoolean ifTrue: [ ^ 1 ] ifFalse: [ ^ 2 ]'.
			'^ aBoolean' }.
		{
			MCPPrintOnStreamRule.
			'probe: aStream aStream nextPutAll: 42 printString; cr'.
			'print: 42;' }.
		{
			MCPIncludesKeyRule.
			'probe: aDictionary ^ aDictionary keys includes: #name'.
			'^ aDictionary includesKey: #name' }.
		{
			MCPDetectIfFoundRule.
			'probe: aCollection (aCollection detect: [ :each | each odd ] ifNone: [ nil ]) ifNotNil: [ :found | found printString ]'.
			'ifFound: [ :found | found printString ]' }.
		{
			MCPSmalltalkGlobalsRule.
			'probe: aName ^ Smalltalk globals at: aName'.
			'^ self class environment at: aName' }.
		{
			MCPSmalltalkGlobalsRule.
			'probe: aName ^ Smalltalk at: aName ifAbsent: [ nil ]'.
			'^ self class environment at: aName ifAbsent: [ nil ]' }.
		{
			MCPSmalltalkGlobalsRule.
			'probe: aName ^ Smalltalk at: aName; includesKey: aName'.
			'^ self class environment' }.
		{
			MCPCollectionAssertionRule.
			'probe: aTest aTest assert: aTest items isEmpty'.
			'aTest assertEmpty: aTest items' }.
		{
			MCPCollectionAssertionRule.
			'probe: aTest aTest assert: aTest items size equals: 0'.
			'aTest assertEmpty: aTest items' }.
		{
			MCPCollectionAssertionRule.
			'probe: aTest aTest deny: aTest items isNotEmpty'.
			'aTest assertEmpty: aTest items' }.
		{
			MCPCollectionAssertionRule.
			'probe: aTest aTest assert: aTest items notEmpty'.
			'aTest denyEmpty: aTest items' }.
		{
			MCPCollectionAssertionRule.
			'probe: aTest aTest assert: (aTest items includesAll: #( 1 2 ))'.
			'aTest assertCollection: aTest items includesAll: #( 1 2 )' }.
		{
			MCPCollectionAssertionRule.
			'probe: aTest aTest deny: (aTest items includesAny: #( 1 2 ))'.
			'aTest denyCollection: aTest items includesAny: #( 1 2 )' }.
		{
			MCPCollectionAssertionRule.
			'probe: aTest aTest assert: aTest items asSet equals: #( 1 2 ) asSet'.
			'aTest assertCollection: aTest items hasSameElements: #( 1 2 )' }.
		{
			MCPAssertEachElementRule.
			'probe: aTest aTest assert: (aTest items allSatisfy: [ :each | each odd ])'.
			'aTest items do: [ :each | aTest assert: each odd ]' }.
		{
			MCPAssertEachElementRule.
			'probe: aTest aTest assert: (aTest items noneSatisfy: [ :each | each odd ])'.
			'aTest items do: [ :each | aTest deny: each odd ]' } } do: [ :sample |
			| changes |
			self ensureMethodSource: sample second protocol: 'tests' on: self targetClass.
			changes := (self dataFrom: (self callToolWith: {
						             (#ruleClasses -> { sample first name }).
						             (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary)) at: #changes.
			self
				assert: (changes collect: [ :each | each at: #selector ] as: Array) equals: #( 'probe:' );
				assert: ((changes first at: #newSource) includesSubstring: sample third) description: sample first name ]
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRuleThatComputesItsReplacementIsApplied [
	"A rule can build its replacement with a block instead of writing it as a pattern. It used to have no pattern form to hand over and was refused; the rule is handed over whole now."

	| changes |
	self ensureMethodSource: 'iconTarget ^ Smalltalk ui icons smallOk' protocol: 'tests' on: self targetClass.
	changes := (self dataFrom: (self callToolWith: {
				             (#ruleClasses -> #( 'ReIconHardcodedMessageRule' )).
				             (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary)) at: #changes.
	self assert: (changes collect: [ :each | each at: #selector ] as: Array) equals: #( 'iconTarget' ).
	self assert: ((changes first at: #newSource) includesSubstring: 'self iconNamed: #smallOk')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRulesApplyUntilNothingMatches [
	"The concatenation rule absorbs one operand per pass. One call ends where the rule is going, not one step towards it."

	| source |
	self
		ensureMethodSource: 'chainTarget: a with: b with: c ^ ''one '' , a , '' two '' , b , '' three '' , c , ''.'''
		protocol: 'tests'
		on: self targetClass.
	self dataFrom: (self callToolWith: {
				 (#ruleClasses -> { MCPStringConcatenationRule name }).
				 (#scope -> { (#classes -> { self targetClassName }) } asDictionary).
				 (#confirm -> true) } asDictionary).
	source := self sourceForSelector: #chainTarget:with:with:.
	self deny: (source includesSubstring: ' , ').
	self assert: (source allRangesOfSubstring: 'streamContents:') size equals: 1.
	self
		assertCollection: ((source substrings: '<<') collect: [ :each | each trimBoth ])
		includesAll: #( '''one ''' 'a' ''' two ''' 'b' ''' three ''' 'c' )
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRulesBesideOneThatKeepsItsMatchStillSettle [
	"The second rule takes three passes: what it produces matches it again."

	self
		assert: (self sourceOf: 'wrapTarget: aValue ^ aValue foo + (aValue , (aValue , (aValue , aValue)))' rewrittenWith: {
					 (self rewriteRuleFrom: '`@a foo' to: '[ `@a foo ] value').
					 (self rewriteRuleFrom: '`@a , (`@b , `@c)' to: '`@a , `@b , `@c') })
		equals: 'wrapTarget: aValue ^ [ aValue foo ] value + (aValue , aValue , aValue , aValue)'
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRulesBesideOneThatKeepsItsMatchTakeFewPasses [
	"The rule that wraps matches at every pass, so waiting for the pass limit would parse and rewrite a growing method each time. The other rules cannot absorb what it leaves: they match nothing there, only the block it adds, or its match in another place than that block."

	| tool |
	tool := MCPToolRewriteMethods new.
	self ensureMethodSource: 'wrapTarget: aValue ^ aValue foo old + aValue old' protocol: 'tests' on: self targetClass.
	{
		(self rewriteRuleFrom: '`@a old' to: '[ `@a old ] value').
		(self rewriteRuleFrom: '`@a zork' to: '`@a zork2').
		(self rewriteRuleFrom: '`@a value' to: '`@a evaluate').
		(self rewriteRuleFrom: '`@a foo not' to: '`@a notFoo') } do: [ :other |
			| rewriter rules |
			rules := tool rewriteRulesFrom: (MCPToolRequest tool: tool arguments: {
						          (#rules -> {
							           (self rewriteRuleFrom: '`@a foo' to: '[ `@a foo ] value').
							           other }).
						          (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary).
			rewriter := MCPCountingRewriter rules: rules.
			self assert: (rewriter executeTree: (self targetClass >> #wrapTarget:) ast).
			self assert: rewriter parseCount < 20 description: [ other printString ] ]
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testRulesOrRuleClassesIsRequired [

	| error result |
	result := self callToolWith: { (#scope -> { (#classes -> { self targetClassName }) } asDictionary) } asDictionary.
	error := self errorFrom: result.
	self assert: (result at: #isError).
	self assert: ((error at: #message) includesSubstring: 'rules, ruleClasses, or both')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testSchemaAdvertisesRewriteContract [

	| matchProperty propertyNames replacementProperty ruleProperties rulesProperty scopeProperty scopePropertyNames tool |
	tool := MCPToolRewriteMethods new.
	propertyNames := tool inputSchema properties collect: [ :each | each name ].
	rulesProperty := self inputPropertyNamed: 'rules' inTool: tool.
	ruleProperties := ((rulesProperty extraProperties at: #items) extraProperties at: #properties) collect: [ :each | each name ].
	matchProperty := ((rulesProperty extraProperties at: #items) extraProperties at: #properties) detect: [ :each |
		                 each name = 'match' ].
	replacementProperty := ((rulesProperty extraProperties at: #items) extraProperties at: #properties) detect: [ :each |
		                       each name = 'replacement' ].
	scopeProperty := self inputPropertyNamed: 'scope' inTool: tool.
	scopePropertyNames := (scopeProperty extraProperties at: #properties) collect: [ :each | each name ].

	self assert: tool name equals: 'method_rewrite'.
	self assertCollection: tool inputSchema required hasSameElements: #( 'scope' ).
	self assert: (tool description includesSubstring: 'Smalltalk AST pattern syntax').
	self assert: (tool description includesSubstring: 'not regex').
	self assert: (rulesProperty extraProperties at: #minItems) equals: 1.
	self assert: (matchProperty extraProperties at: #minLength) equals: 1.
	self assert: (replacementProperty extraProperties at: #minLength) equals: 1.
	self assertCollection: propertyNames hasSameElements: #( 'rules' 'ruleClasses' 'confirm' 'scope' 'offset' ).
	self
		assertCollection: scopePropertyNames
		hasSameElements: #( 'packages' 'classes' 'subclassesOf' 'superclassesOf' 'hierarchyOf' 'side' ).
	self assert: (ruleProperties includes: 'match').
	self assert: (ruleProperties includes: 'replacement').
	self assert: (ruleProperties includes: 'isForMethod')
]

{ #category : 'tests' }
MCPToolRewriteMethodsTest >> testUnsettledTraitRewriteLeavesLocalChangesUnapplied [

	| before error result |
	before := self sourceForSelector: #previewTarget.
	result := self callToolWith: {
			          (#rules -> {
				           (self rewriteRuleFrom: 'self oldValue' to: 'self newValue').
				           (self rewriteRuleFrom: '''from the trait''' to: '''from the trait''') }).
			          (#scope -> { (#classes -> {
				            self targetClassName.
				            MCPToolMethodSearchTraitUser name }) } asDictionary).
			          (#confirm -> true) } asDictionary.
	error := self errorFrom: result.
	self assert: (error at: #errorCode) equals: 'RewriteDoesNotSettle'.
	self assert: (error at: #method) equals: 'TMCPToolMethodSearchFixture>>mcpTraitFixtureValue'.
	self assert: (self sourceForSelector: #previewTarget) equals: before.
	self assert: MCPToolMethodSearchTraitUser new mcpTraitFixtureValue equals: 'from the trait'
]

{ #category : 'private - calling' }
MCPToolRewriteMethodsTest >> toolName [

	^ 'method_rewrite'
]
