"
Tests for the names an evaluation may read although nothing has them when it is compiled, because the code before them brings them.
"
Class {
	#name : 'MCPNamesToComeTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests-Commands',
	#package : 'MCP-Tests',
	#tag : 'Commands'
}

{ #category : 'private' }
MCPNamesToComeTest >> namesIn: aString [

	^ (MCPNamesToCome in: aString) names asSortedCollection asArray
]

{ #category : 'tests' }
MCPNamesToComeTest >> testAMisspellingAfterALoadFailsBeforeAnythingRuns [

	| result |
	self compilerReadsUndeclaredNamesAsNil ifTrue: [ ^ self skip: 'Before Pharo 12, a name nothing declares reads as nil.' ].
	[
		result := self
			          callToolNamed: 'evaluate'
			          withArguments:
				          { (#code
				           ->
				           'Smalltalk globals at: #MCPNobody put: 1. [ Error new load ] on: Error do: [ :e | e return ]. OrderedColection new') }
					          asDictionary.
		self assert: ((self errorFrom: result) at: #errorCode) equals: 'CompileUndeclaredVariable'.
		self
			assert: ((self errorFrom: result) at: #note)
			equals:
			'Did you mean OrderedCollection? Nothing ran. If the load brings OrderedColection, load in one call and use OrderedColection in the next.'.
		self deny: (self class environment includesKey: #MCPNobody) ] ensure: [
		self class environment removeKey: #MCPNobody ifAbsent: [ ] ]
]

{ #category : 'tests' }
MCPNamesToComeTest >> testAMisspellingOfAKnownNameDoesNotCome [

	#( 'OrderedColection' 'OrderdColection' 'Orderedcollection' 'Dictionnary' 'Arary' 'Objet' 'Transcritp' ) do: [ :each |
		self assertEmpty: (self namesIn: 'Metacello new load. ' , each , ' foo') ]
]

{ #category : 'tests' }
MCPNamesToComeTest >> testANameAfterALoadComes [

	self assert: (self namesIn: 'Metacello new baseline: ''Nobody''; load. MCPNobody new') equals: #( #MCPNobody ).
	self
		assert: (self namesIn: 'Metacello new baseline: ''Nobody''; load: #( ''Tests'' ). [ MCPNobody new ] value. MCPNoOne new')
		equals: #( #MCPNoOne #MCPNobody ).
	self assert: (self namesIn: '''nobody.st'' asFileReference fileIn. MCPNobody new') equals: #( #MCPNobody )
]

{ #category : 'tests' }
MCPNamesToComeTest >> testANameIsReadWhenItIsReached [

	| result |
	self deny: (self class environment includesKey: #MCPNobody).
	[
		result := self
			          callToolNamed: 'evaluate'
			          withArguments:
			          { (#code -> 'Smalltalk globals at: #MCPNobody put: 40. Smalltalk globals at: #MCPNobody put: 41. MCPNobody + 1') }
				          asDictionary.
		self assert: ((self dataFrom: result) at: #resultPrintString) equals: '42' ] ensure: [
		self class environment removeKey: #MCPNobody ifAbsent: [ ] ]
]

{ #category : 'tests' }
MCPNamesToComeTest >> testANameThatDidNotComeFailsWhenItIsReached [
	"The answer says that what stands before the name ran, so that the caller does not run it again. Before Pharo 12, the compiler asks nobody for a capitalized name, which reads as nil until something defines it: a load brings it there too, and a name that did not come fails as nil does."

	| result |
	result := self
		          callToolNamed: 'evaluate'
		          withArguments: { (#code -> '[ Error new load ] on: Error do: [ :e | e return ]. MCPNobody new') } asDictionary.
	self assert: (result at: #isError).
	self assert: ((self errorFrom: result) at: #errorCode) equals: 'EvaluationRuntimeError'.
	self compilerReadsUndeclaredNamesAsNil ifTrue: [ ^ self ].
	self assert: ((self summaryFrom: result) includesSubstring:
			 'Undeclared variable: MCPNobody. The code before it ran, and brought nothing of that name.')
]

{ #category : 'tests' }
MCPNamesToComeTest >> testANameThatNothingBringsBeforeItDoesNotCome [
	"A name whose first reading stands before what brings it would be read too soon."

	self assertEmpty: (self namesIn: 'MCPNobody new').
	self assertEmpty: (self namesIn: 'MCPNobody new. Metacello new baseline: ''Nobody''; load. MCPNobody new').
	self assertEmpty: (self namesIn: 'Metacello new baseline: MCPNobody name; load').
	self assertEmpty: (self namesIn: 'MCPNobody new. Object << #MCPNobody').
	self assertEmpty: (self namesIn: 'Object << #MCPNobody package: ''MCP-Nobody''; install. MCPNobodi new')
]

{ #category : 'tests' }
MCPNamesToComeTest >> testANameTheCodeWroteAsASymbolBeforeComes [

	self assert: (self namesIn: 'Object << #MCPNobody package: ''MCP-Nobody''; install. MCPNobody new') equals: #( #MCPNobody ).
	self assert: (self namesIn: '#( #( Object MCPNobody ) ) do: [ :each | each ]. MCPNobody new') equals: #( #MCPNobody )
]

{ #category : 'tests' }
MCPNamesToComeTest >> testAnAssignedALowercaseOrAKnownNameDoesNotCome [

	self assertEmpty: (self namesIn: 'Metacello new load. MCPNobody := 3. MCPNobody + 1').
	self assertEmpty: (self namesIn: 'Metacello new load. nobody foo').
	self assertEmpty: (self namesIn: 'Metacello new load. OrderedCollection new')
]

{ #category : 'tests' }
MCPNamesToComeTest >> testAnotherPrefixIsNoMisspelling [
	"A name that differs from an existing one by its first letters alone is the class of another project."

	self assert: (self namesIn: 'Metacello new load. GRPCServer foo') equals: #( #GRPCServer ).
	self assert: (self namesIn: 'Metacello new load. YTextTest foo') equals: #( #YTextTest )
]
