"
One change a class_update call asks for, planned before any change is made: its action, the context its errors report and, for a slot change, the slot, its new name and its side.

MCPToolUpdateClass orders the plans by action and applies them in that order. While a plan has a definition, an MCPChangeClassDefinitionCommand, running its command checks the change against the class as that definition leaves it, without making it.
"
Class {
	#name : 'MCPClassUpdateSpec',
	#superclass : 'Object',
	#instVars : [
		'requestedContext',
		'updateAction',
		'slotName',
		'newSlotName',
		'classSide',
		'definition'
	],
	#category : 'MCP-IDE-Specs',
	#package : 'MCP-IDE',
	#tag : 'Specs'
}

{ #category : 'instance creation' }
MCPClassUpdateSpec class >> updateAction: anUpdateAction requestedContext: aDictionary [

	^ self new
		  updateAction: anUpdateAction;
		  requestedContext: aDictionary;
		  yourself
]

{ #category : 'testing' }
MCPClassUpdateSpec >> changesDefinition [
	"Whether it changes a part of the class definition that Pharo can install together with the others."

	^ #( 'reparent' 'replaceLayout' 'removeSlot' 'addSlot' 'replaceTraits' 'replaceSharedVariables' 'replaceSharedPools' ) includes:
		  self updateAction
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> classSide [

	^ classSide ifNil: [ false ]
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> classSide: aBoolean [

	classSide := aBoolean
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> definition [

	^ definition
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> definition: aCommandOrNil [
	"The change of the class definition to check this change after, without making it, or nil to make this change."

	definition := aCommandOrNil
]

{ #category : 'testing' }
MCPClassUpdateSpec >> dependsOnDefinition [
	"Whether it changes the class definition, or gives a slot or the class a name that the rest of the definition may take."

	^ self changesDefinition or: [ #( 'renameSlot' 'pullUpSlot' 'pushDownSlot' 'rename' ) includes: self updateAction ]
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> newSlotName [

	^ newSlotName
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> newSlotName: aString [

	newSlotName := aString
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> requestedContext [

	^ requestedContext ifNil: [ Dictionary new ]
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> requestedContext: aDictionary [

	requestedContext := aDictionary ifNil: [ Dictionary new ]
]

{ #category : 'running' }
MCPClassUpdateSpec >> run: aClassCommand [
	"Make the change, or check it without a change to the image, and answer the class."

	^ self definition ifNil: [ aClassCommand execute ] ifNotNil: [ :command | aClassCommand checkAfter: command ]
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> slotName [

	^ slotName
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> slotName: aString [

	slotName := aString
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> updateAction [

	^ updateAction
]

{ #category : 'accessing' }
MCPClassUpdateSpec >> updateAction: anObject [

	updateAction := anObject
]
