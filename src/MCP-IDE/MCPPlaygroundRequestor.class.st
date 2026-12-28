"
I answer the compiler for an evaluation much as a Playground page does: a name the code assigns without declaring it, and that does not start with a capital, becomes a variable of the evaluation. Unlike a Playground, a name the code only reads stays undeclared: that is a typo or a missing selector far more often than a variable meant to be nil, and the compile error says which name. A capitalized name stays undeclared too, so a missing class still fails to compile, unless the code itself brings that class before: MCPNamesToCome tells which names it brings, and MCPNameToCome looks each up when the code reads it.

Each evaluation gets a new requestor, so its variables end with it.

The compiler finds no real requestor API and asks by introspection: needRequestorScope makes it consult me for names, and interactive answering false keeps Pharo 12 from treating me as a user interface.
"
Class {
	#name : 'MCPPlaygroundRequestor',
	#superclass : 'Object',
	#instVars : [
		'bindings',
		'assignedNames'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPPlaygroundRequestor class >> forCode: aString [
	"A faulty parse never raises: code that does not parse fails at compile time with its own message."

	| assignments node |
	node := OCParser parseFaultyExpression: aString.
	assignments := node allChildren select: [ :each | each isAssignment ].
	^ self new
		  assignedNames: (assignments collect: [ :each | each variable name asString ] as: Set);
		  namesToCome: (MCPNamesToCome inNode: node) names;
		  yourself
]

{ #category : 'initialization' }
MCPPlaygroundRequestor >> assignedNames: aSet [

	assignedNames := aSet
]

{ #category : 'binding' }
MCPPlaygroundRequestor >> bindingOf: aString [

	^ bindings at: aString asSymbol ifAbsentPut: [ WorkspaceVariable key: aString asSymbol ]
]

{ #category : 'binding' }
MCPPlaygroundRequestor >> canAddBindingOf: aString [

	^ aString first isUppercase not and: [ assignedNames includes: aString asString ]
]

{ #category : 'binding' }
MCPPlaygroundRequestor >> hasBindingOf: aString [

	^ bindings includesKey: aString asSymbol
]

{ #category : 'initialization' }
MCPPlaygroundRequestor >> initialize [

	super initialize.
	bindings := Dictionary new
]

{ #category : 'testing' }
MCPPlaygroundRequestor >> interactive [

	^ false
]

{ #category : 'initialization' }
MCPPlaygroundRequestor >> namesToCome: someNames [
	"What the code brings before it reads it is looked up when it is read."

	someNames do: [ :each | bindings at: each put: (MCPNameToCome named: each) ]
]

{ #category : 'testing' }
MCPPlaygroundRequestor >> needRequestorScope [

	^ true
]
