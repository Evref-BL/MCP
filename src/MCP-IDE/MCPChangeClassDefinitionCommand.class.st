"
Changes several parts of one class definition at once: its superclass, its layout, the slots a patch adds and removes on either side, its traits, its class variables and its shared pools. A part left nil stays as it is.

Pharo installs the class once, with all the parts, after it has checked the whole definition. So no part is read against a class that has only some of the others: a slot can go in the change that brings a superclass defining it. A slot the class has before and after the change, whichever class defines it, keeps its value in every instance.

The patches may also rename slots, pull them up and push them down. This command leaves that to the commands run after it, and refuses a definition under which they would fail.

	(MCPChangeClassDefinitionCommand className: 'Circle' superclassName: 'Shape')
		sharedVariableNames: #( 'Precision' );
		execute
"
Class {
	#name : 'MCPChangeClassDefinitionCommand',
	#superclass : 'MCPReparentClassCommand',
	#instVars : [
		'layoutName',
		'slotDelta',
		'classSlotDelta',
		'traitNames',
		'sharedVariableNames',
		'sharedPoolNames'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'checking' }
MCPChangeClassDefinitionCommand >> applyToModel: aRBNamespace [
	"Give the class in aRBNamespace, against which a refactoring is checked, the superclass and the variables that this change and the slot renames after it leave it, those of its pools and traits among them. The image is not changed."

	| class modelClass |
	class := self currentClass.
	modelClass := aRBNamespace classNamed: class name.
	self superclassName ifNotNil: [ :name | modelClass superclass: (aRBNamespace classNamed: name asSymbol) ].
	modelClass classVariableNames:
		((self sharedVariableNamesOf: class under: (self superclassOf: class)) collect: [ :each | each asSymbol ] as: Array).
	{
		(modelClass -> (class -> self slotDelta)).
		(modelClass classSide -> (class classSide -> self classSlotDelta)) } do: [ :each |
			each key instanceVariableNames:
				((self slotNamesOf: each value key)
					 collect: [ :name | (each value value renamed at: name ifAbsent: [ name ]) asSymbol ]
					 as: Array) ]
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> builderFor: aClass under: aSuperclass [
	"Pharo's class builder, given the class as it is and then each part the change replaces. The slots are read from the class, as the builder read them: how a builder answers them differs between Pharo versions."

	| builder |
	builder := self builderForReparenting: aClass toSuperclass: aSuperclass.
	builder
		slots: (self slotsFrom: aClass localSlots patchedBy: self slotDelta);
		classSlots: (self slotsFrom: aClass classSide localSlots patchedBy: self classSlotDelta).
	layoutName ifNotNil: [ builder layoutClass: (self resolvedLayoutClassNamed: layoutName) ].
	traitNames ifNotNil: [
			| composition |
			composition := (self resolvedTraitsNamed: traitNames) asTraitComposition.
			builder
				traitComposition: composition;
				classTraitComposition: composition classComposition ].
	sharedVariableNames ifNotNil: [ builder sharedVariables: sharedVariableNames ].
	sharedPoolNames ifNotNil: [
		builder sharedPools: (' ' join: ((self resolvedSharedPoolsNamed: sharedPoolNames) collect: [ :each | each name ])) ].
	^ builder
]

{ #category : 'private - checking' }
MCPChangeClassDefinitionCommand >> checkAccessorsRenamedBy: aSlotDelta in: aBehavior under: aSuperclass [
	"The methods named after a slot are renamed once the class has its new superclass and traits, and none can take a selector that these give the class."

	| givers |
	givers := (self newTraitsOf: aBehavior) asOrderedCollection.
	aSuperclass ifNotNil: [ givers add: aSuperclass ].
	aSlotDelta renamed keysAndValuesDo: [ :old :new |
			(MCPRenameSlotCommand
				 className: self className
				 slotName: old
				 newSlotName: new
				 classSide: aBehavior isMeta) refuseAccessorsGivenBy: givers to: aBehavior ]
]

{ #category : 'private - checking' }
MCPChangeClassDefinitionCommand >> checkAddedBy: aSlotDelta to: aBehavior under: aSuperclass [
	"A slot to add must have a valid name, new to the class as the change leaves it and to its subclasses."

	| taken |
	aSlotDelta added ifEmpty: [ ^ self ].
	taken := self slotNamesOf: aBehavior under: aSuperclass keptBy: aSlotDelta.
	taken addAll: (aBehavior allSubclasses flatCollect: [ :each | self namesOf: each slots ]).
	aSlotDelta addedNames do: [ :each |
			(RBCondition checkInstanceVariableName: each in: aBehavior) ifFalse: [
				self refuse: [ :stream | stream << each << ' is not a valid instance variable name' ] ].
			(taken includes: each) ifTrue: [ self refuseTakenName: each ] ]
]

{ #category : 'checking' }
MCPChangeClassDefinitionCommand >> checkLayoutOf: aClass [
	"A slot that the patch or a trait gives a class whose layout holds none would not be there, one the patch renames or moves would be gone, and so would one it leaves alone. A subclass of such a layout cannot follow a class that gets slots."

	| asksForSlots layoutClass left |
	layoutClass := layoutName ifNil: [ aClass classLayout class ] ifNotNil: [ self resolvedLayoutClassNamed: layoutName ].
	asksForSlots := self slotDelta added isNotEmpty or: [
		                self slotDelta namesMoved isNotEmpty or: [
			                (self newTraitsOf: aClass) anySatisfy: [ :each | each slots isNotEmpty ] ] ].
	asksForSlots ifTrue: [ self refuseSlotsWith: layoutClass ].
	left := traitNames ifNil: [ self namesOf: aClass slots ] ifNotNil: [ self ownSlotNamesOf: aClass ].
	self refuseSlotsWith: layoutClass losing: (left copyWithoutAll: self slotDelta removed).
	((self slotNamesOf: aClass) isNotEmpty or: [ self slotDelta pulledUp isNotEmpty ]) ifTrue: [ self refuseSlotsBelow: aClass ]
]

{ #category : 'private - checking' }
MCPChangeClassDefinitionCommand >> checkPatch: aSlotDelta of: aBehavior under: aSuperclass [
	"A slot to remove, rename or push down must be the class's own, and a slot to rename or move after this change must not have a name that the superclass or a trait then gives the class."

	| given own |
	own := self ownSlotNamesOf: aBehavior.
	aSlotDelta removed , aSlotDelta renamed keys , aSlotDelta pushedDown do: [ :each |
			(own includes: each) ifFalse: [
				self refuse: [ :stream | stream << 'The variable ' << each << ' is not directly defined in the class ' << self className ] ] ].
	self checkAddedBy: aSlotDelta to: aBehavior under: aSuperclass.
	given := self slotNamesGivenTo: aBehavior under: aSuperclass.
	aSlotDelta namesMoved do: [ :each | (given includes: each) ifTrue: [ self refuseTakenName: each ] ].
	self checkSubclassesOf: aBehavior given: given.
	self checkAccessorsRenamedBy: aSlotDelta in: aBehavior under: aSuperclass
]

{ #category : 'private - checking' }
MCPChangeClassDefinitionCommand >> checkPatchesOf: aClass under: aSuperclass [

	self checkLayoutOf: aClass.
	self checkPatch: self slotDelta of: aClass under: aSuperclass.
	self checkPatch: self classSlotDelta of: aClass classSide under: (self superclassOf: aClass classSide)
]

{ #category : 'private - checking' }
MCPChangeClassDefinitionCommand >> checkSubclassesOf: aBehavior given: someNames [
	"A subclass cannot define a slot that the class then gives it. Before Pharo 13, Pharo finds that out only after it has replaced the class."

	aBehavior allSubclasses do: [ :each |
			(self ownSlotNamesOf: each)
				detect: [ :name | someNames includes: name ]
				ifFound: [ :name | self refuse: [ :stream | stream << name << ' is already defined in the subclass ' << each name ] ] ]
]

{ #category : 'accessing' }
MCPChangeClassDefinitionCommand >> classSlotDelta [

	^ classSlotDelta ifNil: [ MCPSlotDelta new ]
]

{ #category : 'accessing' }
MCPChangeClassDefinitionCommand >> classSlotDelta: aSlotDeltaOrNil [

	classSlotDelta := aSlotDeltaOrNil
]

{ #category : 'executing' }
MCPChangeClassDefinitionCommand >> execute [
	"The slot patches are checked and the methods that would lose a variable are named in a warning before Pharo installs the class."

	| class superclass |
	class := self currentClass.
	superclass := self superclassOf: class.
	self checkPatchesOf: class under: superclass.
	self warnOfMethodsUsing: (self variablesLostBy: class under: superclass) below: class.
	self installing: [ (self builderFor: class under: superclass) install ] under: superclass.
	^ self currentClass
]

{ #category : 'checking' }
MCPChangeClassDefinitionCommand >> keepsMethod: aMethod in: aBehavior [
	"Whether aMethod, which aBehavior or a class below it understands, still is there after the change: a new superclass takes away what the old one gave, and new traits what the old ones gave."

	(aBehavior withAllSubclasses includes: aMethod methodClass) ifFalse: [
		^ (self superclassOf: aBehavior) isNotNil and: [ (self superclassOf: aBehavior) includesBehavior: aMethod methodClass ] ].
	^ traitNames isNil or: [ aMethod methodClass ~~ aBehavior or: [ aMethod isFromTrait not ] ]
]

{ #category : 'accessing' }
MCPChangeClassDefinitionCommand >> layoutName: aStringOrNil [

	layoutName := aStringOrNil
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> namesOf: someVariables [

	^ someVariables collect: [ :each | each name asString ] as: Set
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> newTraitsOf: aBehavior [
	"The traits the change gives the class, on that side of it: none when it leaves them as they are."

	^ (self resolvedTraitsNamed: (traitNames ifNil: [ #(  ) ])) collect: [ :each |
			  aBehavior isMeta
				  ifTrue: [ each classSide ]
				  ifFalse: [ each ] ]
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> ownSlotNamesOf: aBehavior [

	^ self namesOf: aBehavior localSlots
]

{ #category : 'private - checking' }
MCPChangeClassDefinitionCommand >> refuse: aBlock [

	RBRefactoringError signal: (String streamContents: aBlock)
]

{ #category : 'private - checking' }
MCPChangeClassDefinitionCommand >> refuseTakenName: aSlotName [

	self refuse: [ :stream | stream << aSlotName << ' is already defined in the class ' << self className << ' or its hierarchy.' ]
]

{ #category : 'accessing' }
MCPChangeClassDefinitionCommand >> sharedPoolNames: someNamesOrNil [

	sharedPoolNames := someNamesOrNil
]

{ #category : 'accessing' }
MCPChangeClassDefinitionCommand >> sharedVariableNames: someNamesOrNil [

	sharedVariableNames := someNamesOrNil
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> sharedVariableNamesOf: aClass under: aSuperclass [
	"The names of the class variables the class sees after the change."

	^ (self namesOf: (self
				    sharedVariablesUnder: aSuperclass
				    own: #(  )
				    pools: (sharedPoolNames ifNil: [ aClass sharedPools ] ifNotNil: [ self resolvedSharedPoolsNamed: sharedPoolNames ])))
		  addAll: ((sharedVariableNames ifNil: [ aClass classVarNames ]) collect: [ :each | each asString ]);
		  yourself
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> sharedVariablesUnder: aSuperclass own: someVariables pools: somePools [
	"The class variables a class under aSuperclass sees, given those it defines and the pools it reads itself."

	| classes |
	classes := aSuperclass
		           ifNil: [ somePools ]
		           ifNotNil: [ somePools asArray , aSuperclass allSharedPools asArray , aSuperclass withAllSuperclasses asArray ].
	^ someVariables asArray
	  , (classes flatCollect: [ :each | each classVarNames collect: [ :name | each classVariableNamed: name ] ])
]

{ #category : 'accessing' }
MCPChangeClassDefinitionCommand >> slotDelta [

	^ slotDelta ifNil: [ MCPSlotDelta new ]
]

{ #category : 'accessing' }
MCPChangeClassDefinitionCommand >> slotDelta: aSlotDeltaOrNil [

	slotDelta := aSlotDeltaOrNil
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> slotNamesGivenTo: aBehavior under: aSuperclass [
	"The names of the slots that side of the class has after the change without defining them: those it inherits and those its traits give it."

	| traitSlots |
	traitSlots := traitNames
		              ifNil: [ aBehavior slots reject: [ :each | each isDefinedByOwningClass ] ]
		              ifNotNil: [ (self newTraitsOf: aBehavior) flatCollect: [ :each | each slots ] ].
	^ (self namesOf: traitSlots)
		  addAll: (self namesOf: (aSuperclass ifNil: [ #(  ) ] ifNotNil: [ aSuperclass allSlots ]));
		  yourself
]

{ #category : 'checking' }
MCPChangeClassDefinitionCommand >> slotNamesOf: aBehavior [
	"The names of the slots that side of the class has after the change."

	| delta |
	delta := aBehavior isMeta
		         ifTrue: [ self classSlotDelta ]
		         ifFalse: [ self slotDelta ].
	^ (self slotNamesOf: aBehavior under: (self superclassOf: aBehavior) keptBy: delta)
		  addAll: delta addedNames;
		  yourself
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> slotNamesOf: aBehavior under: aSuperclass keptBy: aSlotDelta [
	"The names of the slots that side of the class has after the change, but for those the patch adds."

	^ (self slotNamesGivenTo: aBehavior under: aSuperclass)
		  addAll: ((self ownSlotNamesOf: aBehavior) copyWithoutAll: aSlotDelta removed);
		  yourself
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> slotsFrom: someSlots patchedBy: aSlotDelta [
	"Copies, since the new class numbers its slots anew and the instances are read through the slots of the old one."

	^ (someSlots reject: [ :each | aSlotDelta removed includes: each name asString ] thenCollect: [ :each | each copy ]) asArray
	  , (aSlotDelta added collect: [ :each | (MCPSlotSpec from: each) builderValue ] as: Array)
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> slotsLostBy: aBehavior under: aSuperclass patchedBy: aSlotDelta [
	"The slots that side of the class has now and has no slot named like after the change."

	| names |
	names := (self slotNamesOf: aBehavior under: aSuperclass keptBy: aSlotDelta)
		         addAll: aSlotDelta addedNames;
		         yourself.
	^ aBehavior allSlots reject: [ :each | names includes: each name asString ]
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> superclassOf: aBehavior [
	"The superclass that side of the class has after the change."

	| superclass |
	self superclassName ifNil: [ ^ aBehavior superclass ].
	superclass := self resolvedSuperclassNamed: self superclassName.
	^ aBehavior isMeta
		  ifTrue: [ superclass classSide ]
		  ifFalse: [ superclass ]
]

{ #category : 'accessing' }
MCPChangeClassDefinitionCommand >> traitNames: someNamesOrNil [

	traitNames := someNamesOrNil
]

{ #category : 'private' }
MCPChangeClassDefinitionCommand >> variablesLostBy: aClass under: aSuperclass [
	"The variables the class has now that nothing of the same name replaces after the change."

	| now names |
	now := self
		       sharedVariablesUnder: aClass superclass
		       own: (aClass classVarNames collect: [ :each | aClass classVariableNamed: each ])
		       pools: aClass sharedPools.
	names := self sharedVariableNamesOf: aClass under: aSuperclass.
	^ (self slotsLostBy: aClass under: aSuperclass patchedBy: self slotDelta) asArray
	  , (self slotsLostBy: aClass classSide under: (aSuperclass ifNotNil: [ aSuperclass classSide ]) patchedBy: self classSlotDelta)
			  asArray , (now reject: [ :each | names includes: each name asString ])
]
