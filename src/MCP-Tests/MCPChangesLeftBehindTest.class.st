"
What test_run says of code that a test changed in a package of a repository and did not put back, since the next export would write it. Each test makes a test class whose only test does what its source says, and runs it with the tool.

	MCPChangesLeftBehindTest debug: #testAMethodATestAddsIsNamed
"
Class {
	#name : 'MCPChangesLeftBehindTest',
	#superclass : 'MCPRepositoryHeadTest',
	#category : 'MCP-Tests-Utilities',
	#package : 'MCP-Tests',
	#tag : 'Utilities'
}

{ #category : 'asserting' }
MCPChangesLeftBehindTest >> assertATestThatDoes: aBlock leaves: aString [
	"aBlock takes the class of the second package of the checkout."

	self withCheckoutDo: [ :repositoryName :location |
			| warnings |
			warnings := self warningsOfATestThatDoes: [ aBlock value: (self classNamed: 'MCPLineEndsBeta') ].
			self assert: warnings size equals: 1.
			self assert: (warnings first includesSubstring: (': {1}.' format: { aString })) description: warnings first ]
]

{ #category : 'asserting' }
MCPChangesLeftBehindTest >> assertATestThatDoesLeavesNothing: aBlock [

	self withCheckoutDo: [ :repositoryName :location |
		self assertEmpty: (self warningsOfATestThatDoes: [ aBlock value: (self classNamed: 'MCPLineEndsBeta') ]) ]
]

{ #category : 'helpers' }
MCPChangesLeftBehindTest >> leavingTestName [

	^ 'MCPLineEndsLeavingTest'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAClassATestAddsIsNamedWithoutItsMethods [

	[
		self
			assertATestThatDoes: [ :class |
			(self createClassNamed: 'MCPLineEndsLeft' inPackageNamed: 'MCPLineEnds-B') compile: 'left ^ 1' classified: 'accessing' ]
			leaves: 'added MCPLineEndsLeft' ] ensure: [ self removeClassNamed: 'MCPLineEndsLeft' ]
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAClassATestCommentsIsNamed [

	self assertATestThatDoes: [ :class | class comment: 'Left by a test.' ] leaves: 'changed MCPLineEndsBeta'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAClassATestGivesASlotIsNamed [

	self assertATestThatDoes: [ :class | class addInstVarNamed: 'left' ] leaves: 'changed MCPLineEndsBeta'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAClassATestRemovesIsNamed [

	self assertATestThatDoes: [ :class | class removeFromSystem ] leaves: 'removed MCPLineEndsBeta'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAMethodATestAddsIsNamed [

	self assertATestThatDoes: [ :class | class compile: 'left ^ 1' classified: 'accessing' ] leaves: 'added MCPLineEndsBeta>>#left'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAMethodATestChangesIsNamed [

	self
		assertATestThatDoes: [ :class | class compile: 'one ^ 12345' classified: (class >> #one) protocolName ]
		leaves: 'changed MCPLineEndsBeta>>#one'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAMethodATestMovesToAnotherProtocolIsNamed [

	self
		assertATestThatDoes: [ :class | class compile: (class >> #one) sourceCode classified: 'left there' ]
		leaves: 'changed MCPLineEndsBeta>>#one'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAMethodATestRemovesIsNamed [

	self assertATestThatDoes: [ :class | class removeSelector: #one ] leaves: 'removed MCPLineEndsBeta>>#one'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAMethodOfTheClassSideIsNamedWithItsSide [

	self
		assertATestThatDoes: [ :class | class class compile: 'left ^ 1' classified: 'accessing' ]
		leaves: 'added MCPLineEndsBeta class>>#left'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testAnExtensionATestRemovesIsNamed [
	"Its class is of a package that no repository holds, and before Pharo 12 a removed method no longer knows its package."

	[
		self withCheckoutDo: [ :repositoryName :location |
				| extended warnings |
				extended := self createClassNamed: 'MCPLineEndsLeft' inPackageNamed: 'MCPLineEndsElsewhere'.
				extended compile: 'left ^ 1' classified: '*MCPLineEnds-B'.
				warnings := self warningsOfATestThatDoes: [ extended removeSelector: #left ].
				self assert: warnings size equals: 1.
				self assert: (warnings first includesSubstring: ': removed MCPLineEndsLeft>>#left.') description: warnings first ] ] ensure: [
		self removeClassNamed: 'MCPLineEndsLeft' ]
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testManyChangesAreCounted [

	self
		assertATestThatDoes: [ :class | 1 to: 7 do: [ :each | class compile: ('left{1} ^ 1' format: { each }) classified: 'accessing' ] ]
		leaves:
		'added MCPLineEndsBeta>>#left1, added MCPLineEndsBeta>>#left2, added MCPLineEndsBeta>>#left3, added MCPLineEndsBeta>>#left4, added MCPLineEndsBeta>>#left5 and 2 more'
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testWhatATestPutsBackIsNotNamed [

	self assertATestThatDoesLeavesNothing: [ :class |
			| comment method protocol source |
			method := class >> #one.
			source := method sourceCode.
			protocol := method protocolName.
			class compile: 'one ^ 12345' classified: 'left there'.
			class removeSelector: #one.
			class compile: source classified: protocol.
			class compile: 'left ^ 1' classified: 'accessing'.
			class removeSelector: #left.
			comment := class mcpComment.
			class comment: 'Left by a test.'.
			class comment: comment.
			class addInstVarNamed: 'left'.
			class removeInstVarNamed: 'left'.
			class rename: #MCPLineEndsLeft.
			class rename: #MCPLineEndsBeta.
			(self createClassNamed: 'MCPLineEndsLeft' inPackageNamed: 'MCPLineEnds-B') compile: 'left ^ 1' classified: 'accessing'.
			self removeClassNamed: 'MCPLineEndsLeft' ]
]

{ #category : 'tests' }
MCPChangesLeftBehindTest >> testWhatNoRepositoryHoldsIsNotNamed [
	"No export writes it."

	[
		self assertATestThatDoesLeavesNothing: [ :class |
			(self createClassNamed: 'MCPLineEndsLeft' inPackageNamed: 'MCPLineEndsElsewhere') compile: 'left ^ 1' classified: 'accessing' ] ]
		ensure: [ self removeClassNamed: 'MCPLineEndsLeft' ]
]

{ #category : 'helpers' }
MCPChangesLeftBehindTest >> warningsOfATestThatDoes: aBlock [
	"The one test runs aBlock, which its class holds. That class is in a package that no repository holds."

	| testClass |
	testClass := self
		             createClassNamed: self leavingTestName
		             superclassName: 'TestCase'
		             slots: #(  )
		             classSlots: #( 'action' ).
	^ [
		  | result |
		  testClass class compile: 'action: aBlock action := aBlock' classified: 'accessing'.
		  testClass class compile: 'act action value' classified: 'accessing'.
		  testClass compile: 'testAct self class act' classified: 'tests'.
		  testClass action: aBlock.
		  result := self callToolNamed: 'test_run' withArguments: { (#classes -> { self leavingTestName }) } asDictionary.
		  self assert: ((self dataFrom: result) at: #passedCount) equals: 1.
		  self warningsFrom: result ] ensure: [ self removeClassNamed: self leavingTestName ]
]
