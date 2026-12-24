"
Moves a slot up or down a class hierarchy and answers the class.

It performs pull-up or push-down refactorings for instance-side or class-side slots.
"
Class {
	#name : 'MCPMoveSlotCommand',
	#superclass : 'MCPClassSlotCommand',
	#instVars : [
		'direction'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPMoveSlotCommand class >> className: aClassName slotName: aSlotName direction: aDirection classSide: aBoolean [

	^ self new
		  className: aClassName;
		  slotName: aSlotName;
		  direction: aDirection;
		  classSide: aBoolean;
		  yourself
]

{ #category : 'private' }
MCPMoveSlotCommand >> applyToBehavior: aBehavior [

	self validatePullUpInto: aBehavior.
	self direction = 'pullUpSlot' ifTrue: [
			self
				refuseSlotsWith: aBehavior classLayout class;
				refuseSlotsBelow: aBehavior ].
	(self refactoringForBehavior: aBehavior) execute
]

{ #category : 'executing' }
MCPMoveSlotCommand >> checkAfter: aDefinitionCommand [

	| behavior |
	behavior := self refactoringBehaviorForClass: self currentClass.
	self validatePullUpInto: behavior.
	aDefinitionCommand checkLayoutOf: self currentClass.
	(self refactoringForBehavior: behavior) checkPreconditions.
	^ self currentClass
]

{ #category : 'accessing' }
MCPMoveSlotCommand >> direction [

	^ direction
]

{ #category : 'accessing' }
MCPMoveSlotCommand >> direction: aDirection [

	direction := aDirection
]

{ #category : 'private' }
MCPMoveSlotCommand >> pullUpRefusalFor: aSlot in: aBehavior [
	"A slot the class defines itself suggests the caller named the class the slot is in, so the answer names the superclass to use. A slot a trait supplies is not the class's to move, and no superclass would help."

	^ String streamContents: [ :stream |
			  stream << self className << ' already has ' << self slotName.
			  aSlot isDefinedByOwningClass
				  ifTrue: [
						  stream << '. pullUp moves a slot into the class it names, from the subclasses that define it'.
						  aBehavior instanceSide superclass ifNotNil: [ :superclass |
							  stream << ': name ' << superclass name << ' to move ' << self slotName << ' up from ' << self className ] ]
				  ifFalse: [ stream << ', which the trait ' << aSlot definingClass name << ' supplies' ].
			  stream nextPut: $. ]
]

{ #category : 'private' }
MCPMoveSlotCommand >> refactoringForBehavior: aBehavior [

	^ (self direction = 'pullUpSlot'
		   ifTrue: [ RePullUpInstanceVariableRefactoring ]
		   ifFalse: [
				   self direction = 'pushDownSlot'
					   ifTrue: [ RBPushDownInstanceVariableRefactoring ]
					   ifFalse: [ Error signal: 'direction must be pullUpSlot or pushDownSlot.' ] ]) variable: self slotName class: aBehavior
]

{ #category : 'accessing' }
MCPMoveSlotCommand >> unrestoredHolders [
	"The objects below the class that held a value in the slot, if the move stopped partway with their class lacking it. The class's own instances lose the slot to a push-down."

	| behavior |
	heldValues ifNil: [ ^ #(  ) ].
	behavior := self refactoringBehaviorForClass: self currentClass.
	^ heldValues
		  select: [ :each |
				  each value key = self slotName asSymbol and: [
						  each value value isNotNil and: [
							  (each key class inheritsFrom: behavior) and: [ (each key class hasSlotNamed: self slotName) not ] ] ] ]
		  thenCollect: [ :each | each key ]
]

{ #category : 'private' }
MCPMoveSlotCommand >> validatePullUpInto: aBehavior [
	"A pull-up moves the slot into the class it names. Named on a class that already has the slot, the refactoring fails on a duplicate slot without saying which class to name."

	self direction = 'pullUpSlot' ifFalse: [ ^ self ].
	aBehavior slots
		detect: [ :each | each name asString = self slotName ]
		ifFound: [ :slot | RBRefactoringError signal: (self pullUpRefusalFor: slot in: aBehavior) ]
		ifNone: [ ]
]
