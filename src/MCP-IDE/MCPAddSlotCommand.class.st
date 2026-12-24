"
Adds a slot to a class or metaclass through the refactoring engine.
"
Class {
	#name : 'MCPAddSlotCommand',
	#superclass : 'MCPClassSlotCommand',
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPAddSlotCommand class >> className: aClassName slotName: aSlotName classSide: aBoolean [

	^ self new
		  className: aClassName;
		  slotName: aSlotName;
		  classSide: aBoolean;
		  yourself
]

{ #category : 'private' }
MCPAddSlotCommand >> applyToBehavior: aBehavior [
	"The refactoring takes a name and adds a plain slot. A name the hierarchy already uses is refused first, as a rename refuses it: the refactoring's own refusal reads the other way round. So is a layout that has no place for the slot. A definition, checked first too, then gives that slot, which holds nothing yet, its kind."

	| definition slot |
	definition := MCPSlotSpec from: self slotName.
	definition isDefinition ifTrue: [ slot := definition slot ].
	(self hierarchyDefinesSlotNamed: definition name inBehavior: aBehavior) ifTrue: [
			RBRefactoringError signal: (String streamContents: [ :stream |
					 stream << definition name << ' is already defined in the class ' << self className << ' or its hierarchy.' ]) ].
	self
		refuseSlotsWith: aBehavior classLayout class;
		refuseSlotsBelow: aBehavior.
	(RBAddInstanceVariableRefactoring variable: definition name class: aBehavior) execute.
	slot ifNil: [ ^ self ].
	aBehavior
		removeSlot: (aBehavior slotNamed: slot name);
		addSlot: slot
]
