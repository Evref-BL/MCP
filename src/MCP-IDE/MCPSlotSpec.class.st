"
One slot as class_create and class_update take it: a name, or a definition, name => SlotClass with its arguments a message to the slot class, as Tonel writes a slot and class_get prints it.

A definition is evaluated, as Monticello evaluates one it loads, with a # before its name when it has none, and must answer a slot. Either may come as class_get prints it, between single quotes and with the #.
"
Class {
	#name : 'MCPSlotSpec',
	#superclass : 'Object',
	#instVars : [
		'text'
	],
	#category : 'MCP-IDE-Specs',
	#package : 'MCP-IDE',
	#tag : 'Specs'
}

{ #category : 'instance creation' }
MCPSlotSpec class >> from: aString [
	"The slot an entry of class_create's or class_update's slots names or defines."

	^ self new initializeText: aString
]

{ #category : 'accessing' }
MCPSlotSpec >> builderValue [
	"What the class builder takes: the slot a definition evaluates to, or the name."

	^ self isDefinition
		  ifTrue: [ self slot ]
		  ifFalse: [ self name asSymbol ]
]

{ #category : 'checking' }
MCPSlotSpec >> check [
	"Refuse a definition that does not define a slot, before anything changes."

	self isDefinition ifTrue: [ self slot ]
]

{ #category : 'initialization' }
MCPSlotSpec >> initializeText: aString [
	"The entry as written, without the quotes class_get prints around it."

	| trimmed |
	trimmed := aString asString trimBoth.
	(trimmed size >= 2 and: [ trimmed first = $' and: [ trimmed last = $' ] ]) ifTrue: [
		trimmed := (trimmed copyFrom: 2 to: trimmed size - 1) trimBoth ].
	text := trimmed
]

{ #category : 'testing' }
MCPSlotSpec >> isDefinition [
	"Whether the entry defines the slot's kind, rather than naming a plain slot."

	^ text includesSubstring: '=>'
]

{ #category : 'accessing' }
MCPSlotSpec >> kindText [
	"What follows =>: the slot class and the message its arguments make."

	^ (text copyFrom: (text indexOfSubCollection: '=>') + 2 to: text size) trimBoth
]

{ #category : 'accessing' }
MCPSlotSpec >> name [
	"The slot's name, without the # class_get prints before it."

	| name |
	name := self isDefinition
		        ifTrue: [ (text copyFrom: 1 to: (text indexOfSubCollection: '=>') - 1) trimBoth ]
		        ifFalse: [ text ].
	^ (name beginsWith: '#')
		  ifTrue: [ name allButFirst ]
		  ifFalse: [ name ]
]

{ #category : 'checking' }
MCPSlotSpec >> signalInvalid: aReason [

	MCPCommandError
		signalErrorCode: #InvalidSlotDefinition
		message: (String streamContents: [ :stream |
					 stream << text << ' does not define a slot: ' << aReason
					 <<
					 '. A slot definition reads name => SlotClass, its arguments a message to the slot class, as in count => InitializedSlot default: 0.' ])
		details: { (#slot -> text) } asDictionary
]

{ #category : 'accessing' }
MCPSlotSpec >> slot [
	"The slot the definition evaluates to, refused when it does not define one."

	| slot slotClass |
	self slotClassName ifEmpty: [ self signalInvalid: 'it names no slot class after =>' ].
	slotClass := self class environment classNamed: self slotClassName.
	slotClass ifNil: [
		self signalInvalid: (String streamContents: [ :stream | stream << self slotClassName << ' is no class in the image' ]) ].
	(slotClass isClass and: [ slotClass includesBehavior: Slot ]) ifFalse: [
		self signalInvalid: (String streamContents: [ :stream | stream << self slotClassName << ' is no slot class' ]) ].
	slot := [
	        Smalltalk compiler evaluate: (String streamContents: [ :stream | stream << '#' << self name << ' => ' << self kindText ]) ]
		        on: Error
		        do: [ :error | self signalInvalid: (error mcpTextFrom: [ error messageText ]) ].
	(slot isKindOf: Slot) ifFalse: [
		self signalInvalid: (String streamContents: [ :stream | stream << 'it answers ' << slot printString << ', which is no slot' ]) ].
	^ slot
]

{ #category : 'accessing' }
MCPSlotSpec >> slotClassName [

	^ self kindText substrings ifEmpty: [ '' ] ifNotEmpty: [ :words | words first ]
]

{ #category : 'accessing' }
MCPSlotSpec >> text [

	^ text
]
