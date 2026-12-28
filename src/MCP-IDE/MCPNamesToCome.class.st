"
I tell which names an evaluation may read although nothing has them when it is compiled, because code before them brings them:

- the code wrote the name as a symbol before, as the definition of a class does;
- the code loads something before, and the name does not look like a misspelling of one the image has.

Every other name that nothing declares stays an error of the compilation, so that nothing runs.

	(MCPNamesToCome in: 'Object << #Foo package: ''Foo''; install. Foo new. Fooo new') names ""a Set(#Foo)""

	(MCPNamesToCome in: 'Metacello new baseline: ''Foo''; load. FooTest suite run. OrderedColection new') names ""a Set(#FooTest)""
"
Class {
	#name : 'MCPNamesToCome',
	#superclass : 'Object',
	#instVars : [
		'node'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPNamesToCome class >> in: aString [
	"A faulty parse never raises: code that does not parse fails at compile time with its own message."

	^ self inNode: (OCParser parseFaultyExpression: aString)
]

{ #category : 'instance creation' }
MCPNamesToCome class >> inNode: aNode [

	^ self new initializeNode: aNode
]

{ #category : 'private' }
MCPNamesToCome >> existingNameLike: aString [
	"The name the image has that aString looks like a misspelling of, or nil: the letters of a short name differ by one, those of a long one by two, or two are swapped. The first letter is the same, because the classes of two projects often differ by their prefix alone, as GRPCServer and JRPCServer do."

	| allowed requested |
	requested := aString asString asLowercase.
	allowed := requested size < 10
		           ifTrue: [ 1 ]
		           ifFalse: [ 2 ].
	^ self class environment keys
		  detect: [ :each |
				  (each size - requested size) abs <= allowed and: [
					  each first asLowercase = requested first and: [ self is: each asString asLowercase within: allowed of: requested ] ] ]
		  ifNone: [ nil ]
]

{ #category : 'private' }
MCPNamesToCome >> firstPositionOf: aString [

	^ (self variableNodes select: [ :each | each name asString = aString asString ])
		  inject: SmallInteger maxVal
		  into: [ :first :each | first min: each start ]
]

{ #category : 'initialization' }
MCPNamesToCome >> initializeNode: aNode [

	node := aNode
]

{ #category : 'private' }
MCPNamesToCome >> is: existingName within: anInteger of: requestedName [
	"Two swapped letters count as one mistake."

	| distance |
	distance := MCPScopeNameSuggester editDistanceBetween: requestedName and: existingName.
	^ distance <= anInteger or: [ distance = 2 and: [ requestedName asBag = existingName asBag ] ]
]

{ #category : 'testing' }
MCPNamesToCome >> isLoadedBefore: aString [

	| position |
	position := self firstPositionOf: aString.
	^ node allChildren anySatisfy: [ :each |
		  each isMessage and: [ (self loadingSelectors includes: each selector) and: [ each stop < position ] ] ]
]

{ #category : 'testing' }
MCPNamesToCome >> isWrittenAsSymbolBefore: aString [
	"The items of a literal array are nodes of their own."

	| position symbol |
	position := self firstPositionOf: aString.
	symbol := aString asSymbol.
	^ node allChildren anySatisfy: [ :each | each isLiteralNode and: [ each value == symbol and: [ each stop < position ] ] ]
]

{ #category : 'private' }
MCPNamesToCome >> loadingSelectors [
	"What Metacello, Gofer and the files of sources are loaded with."

	^ #( #load #load: #fileIn #fileIn: #evaluateFileNamed: )
]

{ #category : 'accessing' }
MCPNamesToCome >> names [

	^ self unknownNames select: [ :each |
		  (self isWrittenAsSymbolBefore: each) or: [ (self isLoadedBefore: each) and: [ (self existingNameLike: each) isNil ] ] ]
]

{ #category : 'accessing' }
MCPNamesToCome >> noteFor: aString [
	"Why a name that follows a load is refused all the same, or nil for a name that follows none."

	| existing |
	((self unknownNames includes: aString asSymbol) and: [ self isLoadedBefore: aString ]) ifFalse: [ ^ nil ].
	existing := self existingNameLike: aString.
	^ existing ifNotNil: [
			  'Did you mean {1}? Nothing ran. If the load brings {2}, load in one call and use {2} in the next.' format: {
					  existing.
					  aString } ]
]

{ #category : 'private' }
MCPNamesToCome >> unknownNames [
	"The capitalized names the code only reads, and nothing declares."

	| assigned |
	assigned := (node allChildren select: [ :each | each isAssignment ]) collect: [ :each | each variable name asSymbol ] as: Set.
	^ (self variableNodes collect: [ :each | each name asSymbol ] as: Set) reject: [ :each |
		  each first isUppercase not or: [ (assigned includes: each) or: [ self class environment includesKey: each ] ] ]
]

{ #category : 'private' }
MCPNamesToCome >> variableNodes [

	^ node allChildren select: [ :each | each isVariable ]
]
