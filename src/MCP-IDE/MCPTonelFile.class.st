"
The text of a Tonel file of a class, a trait or an extension, cut into its beginning, which is all before the first method, and its methods in their order.

Tonel's writer sorts the methods of a file. A file that keeps them in another order would then differ in every method that moves, so an export puts the methods it wrote back in the order they had:

	(MCPTonelFile fromString: written) contentsInOrderOf: (MCPTonelFile fromString: held)

Pharo's own TonelParser finds where each method ends, so brackets, or a whole Tonel method, in a string or a comment are left alone.

definedName is the name of the class, the trait or the extended class. beginning is a string, and so is ending, the blanks after the last method. methods has the text of each method, with the blank lines and the category line above it, by its class, its side and its selector.
"
Class {
	#name : 'MCPTonelFile',
	#superclass : 'Object',
	#instVars : [
		'beginning',
		'methods',
		'ending',
		'definedName'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'instance creation' }
MCPTonelFile class >> fromString: aString [
	"The file aString is the text of, or nil when it cannot be read as one, or when it writes a method twice."

	^ [ self new readFrom: aString ]
		  on: Error
		  do: [ nil ]
]

{ #category : 'accessing' }
MCPTonelFile >> contentsInOrderOf: aTonelFile [
	"My text, with the methods we both have in the order aTonelFile has them. A method only I have stays after the one it follows here."

	^ String streamContents: [ :stream |
			  stream << beginning.
			  (self methodKeysInOrderOf: aTonelFile) do: [ :each | stream << (methods at: each) ].
			  stream << ending ]
]

{ #category : 'accessing' }
MCPTonelFile >> definedName [
	"The name of the class, the trait or the extended class, or nil when the file gives none."

	^ definedName
]

{ #category : 'private' }
MCPTonelFile >> keyOf: aSignature [
	"A signature as TonelParser reads it: the class with its side, then the selector with its arguments, whose names can change."

	^ aSignature first asArray copyWith: (self class compiler parseSelector: aSignature second)
]

{ #category : 'accessing' }
MCPTonelFile >> methodKeys [
	"The class, the side and the selector of each method, in the order of the file."

	^ methods keys
]

{ #category : 'private' }
MCPTonelFile >> methodKeysInOrderOf: aTonelFile [

	| keys previous |
	keys := OrderedCollection new.
	aTonelFile methodKeys select: [ :each | methods includesKey: each ] thenDo: [ :each | keys add: each ].
	self methodKeys do: [ :each |
			(keys includes: each) ifFalse: [ previous ifNil: [ keys addFirst: each ] ifNotNil: [ keys add: each after: previous ] ].
			previous := each ].
	^ keys
]

{ #category : 'initialization' }
MCPTonelFile >> readFrom: aString [

	| parser stream |
	stream := aString readStream.
	parser := TonelParser on: stream.
	parser separator.
	stream peek = $" ifTrue: [ parser comment ].
	stream
		upTo: ${;
		skip: -1.
	definedName := parser metadata at: #name ifPresent: [ :name | name asString ] ifAbsent: [ nil ].
	beginning := aString copyFrom: 1 to: stream position.
	self readMethodsOf: aString from: stream with: parser
]

{ #category : 'initialization' }
MCPTonelFile >> readMethodsOf: aString from: aStream with: aParser [

	| start |
	methods := OrderedDictionary new.
	[
		start := aStream position.
		aParser separator.
		aStream atEnd ] whileFalse: [
			| key |
			aStream peek = ${ ifTrue: [
					aParser metadata.
					aParser separator ].
			key := self keyOf: aParser method.
			aParser methodBody.
			(methods includesKey: key) ifTrue: [ self error: 'The file writes a method twice' ].
			methods at: key put: (aString copyFrom: start + 1 to: aStream position) ].
	ending := aString copyFrom: start + 1 to: aString size
]
