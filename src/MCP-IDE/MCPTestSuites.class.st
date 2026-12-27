"
The suites of the test classes one test_run call selects, and which of their cases a selection has taken to run.

Each class's suite is built once, so a case that a package, its class and its method all select is one object, and is taken once. Every case of a suite is taken, as SUnit runs every one: a suite may hold several cases of one method, which differ only by the data its class gave them.

The suites of two classes may hold the same test, as the suite of an abstract test class holds the tests of its subclasses. It is taken once when nothing but its class and its method makes it, for then both cases are the same test.

	| suites |
	suites := MCPTestSuites new.
	suites takeNewAmong: (suites casesOf: SetTest). ""every case of the suite""
	suites takeNewAmong: (suites casesOf: SetTest). ""#()""
"
Class {
	#name : 'MCPTestSuites',
	#superclass : 'Object',
	#instVars : [
		'casesByClass',
		'suiteClasses',
		'takenCases',
		'takenPlainCases'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'accessing' }
MCPTestSuites >> casesIn: aSuite [
	"The cases of aSuite and of the suites in it, in the order they run."

	^ Array streamContents: [ :stream | aSuite mcpTestCasesDo: [ :each | stream nextPut: each ] ]
]

{ #category : 'accessing' }
MCPTestSuites >> casesOf: aTestClass [
	"The cases of aTestClass's suite, the same objects each time."

	^ casesByClass at: aTestClass ifAbsentPut: [
			  | cases |
			  cases := self casesIn: aTestClass suite.
			  cases do: [ :each | suiteClasses at: each put: aTestClass ].
			  cases ]
]

{ #category : 'initialization' }
MCPTestSuites >> initialize [

	super initialize.
	casesByClass := IdentityDictionary new.
	suiteClasses := IdentityDictionary new.
	takenCases := IdentitySet new.
	takenPlainCases := Dictionary new
]

{ #category : 'testing' }
MCPTestSuites >> isHeldByItsClass: aTestCase [
	"Whether the suite of the class of aTestCase holds the same test, so that naming the method in that class runs it."

	(self suiteClassOf: aTestCase) == aTestCase class ifTrue: [ ^ true ].
	^ (self isPlain: aTestCase) and: [
		  (self casesOf: aTestCase class) anySatisfy: [ :each | each selector == aTestCase selector and: [ self isPlain: each ] ] ]
]

{ #category : 'testing' }
MCPTestSuites >> isPlain: aTestCase [
	"Whether nothing but its class and its method makes aTestCase: every variable but its selector is still nil. It is asked before the case runs, since SUnit sets the variables to nil after."

	^ aTestCase class allInstVarNames allSatisfy: [ :each | each = 'testSelector' or: [ (aTestCase instVarNamed: each) isNil ] ]
]

{ #category : 'testing' }
MCPTestSuites >> isTaken: aTestCase [
	"Whether aTestCase was taken, or the same test was from the suite of another class."

	| suiteClass |
	(takenCases includes: aTestCase) ifTrue: [ ^ true ].
	(self isPlain: aTestCase) ifFalse: [ ^ false ].
	suiteClass := self suiteClassOf: aTestCase.
	^ (takenPlainCases at: (self plainKeyOf: aTestCase) ifAbsent: [ suiteClass ]) ~~ suiteClass
]

{ #category : 'private' }
MCPTestSuites >> plainKeyOf: aTestCase [

	^ aTestCase class -> aTestCase selector
]

{ #category : 'accessing' }
MCPTestSuites >> suiteClassOf: aTestCase [
	"The class whose suite holds aTestCase, which need not be the class of the case."

	^ suiteClasses at: aTestCase ifAbsent: [ aTestCase class ]
]

{ #category : 'taking' }
MCPTestSuites >> takeNewAmong: someTestCases [
	"Those of someTestCases that no earlier call took, all of them taken now. A case that one suite holds twice runs twice, as under SUnit."

	| new |
	new := Array streamContents: [ :stream |
			       someTestCases do: [ :each |
					       (self isTaken: each) ifFalse: [
							       self takePlain: each.
							       stream nextPut: each ] ] ].
	takenCases addAll: new.
	^ new
]

{ #category : 'private' }
MCPTestSuites >> takePlain: aTestCase [
	"Remembers which class's suite a test came from first, so that the suites of the others leave it."

	(self isPlain: aTestCase) ifTrue: [
		takenPlainCases at: (self plainKeyOf: aTestCase) ifAbsentPut: [ self suiteClassOf: aTestCase ] ]
]
