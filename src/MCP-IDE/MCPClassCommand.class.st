"
Abstract operation on one class, existing or about to be made, named by className.

Executing it answers the class as it is after the change.
"
Class {
	#name : 'MCPClassCommand',
	#superclass : 'MCPCommand',
	#instVars : [
		'className'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'testing' }
MCPClassCommand class >> isAbstract [

	^ self == MCPClassCommand
]

{ #category : 'executing' }
MCPClassCommand >> checkAfter: aDefinitionCommand [
	"Refuse what execute would refuse once aDefinitionCommand has changed the definition of the class, without changing the image, and answer the class. A call that asks for several changes checks each one before it makes the first. A command whose own refusals all come before its first change, or that refuses nothing, needs no check of its own."

	^ self currentClass
]

{ #category : 'introspection' }
MCPClassCommand >> className [

	^ className
]

{ #category : 'accessing' }
MCPClassCommand >> className: aClassName [

	className := aClassName
]

{ #category : 'private' }
MCPClassCommand >> currentClass [

	^ MCPImageLookup classNamed: self className
]

{ #category : 'private' }
MCPClassCommand >> installing: aBlock [

	^ self installing: aBlock under: self currentClass superclass
]

{ #category : 'private' }
MCPClassCommand >> installing: aBlock under: aSuperclass [
	"Pharo migrates the instances of each class it reshapes inside a block that stops any unwinding through it: an exception there reaches the handler around the call, whose answer is dropped, and Pharo goes on without installing that new class, which it has already listed among the subclasses of its superclass, aSuperclass for the class the command names. The first exception whose handling unwinds is noted, and if Pharo goes on, the subclass links are repaired once it is done and the change fails, naming the classes Pharo abandoned. Pharo reshapes the classes one at a time, so it may have changed the class the command names before abandoning a subclass, which keeps its old shape. One a handler resumes is no failure. An exception that ends the install, as when a subclass cannot follow a new layout, can leave the same links broken, which are repaired on its way out."

	| failure reshaped value |
	reshaped := self currentClass withAllSubclasses.
	value := [
		         aBlock
			         on: Exception
			         do: [ :exception | exception resume: ([ exception outer ] ifCurtailed: [ failure ifNil: [ failure := exception ] ]) ] ]
		         ifCurtailed: [ self restoreHierarchyOf: reshaped afterAbandonedInstallUnder: aSuperclass ].
	failure ifNotNil: [
			| abandoned named |
			abandoned := self restoreHierarchyOf: reshaped afterAbandonedInstallUnder: aSuperclass.
			named := self currentClass name.
			Error signal: (String streamContents: [ :stream |
						 stream << 'Pharo '.
						 (abandoned includes: named) ifFalse: [ stream << 'changed ' << named << ' but ' ].
						 stream << 'abandoned installing the new ' << (', ' join: abandoned asSortedCollection) << ' after ' << failure description ]) ].
	^ value
]

{ #category : 'private' }
MCPClassCommand >> methodsUsing: someVariables below: aClass [
	"The methods at or below aClass, on either side, that read or write one of someVariables, each with the names of those it uses. A method is matched on the variable its name is bound to, so a temporary of the same name does not count. A trait's methods are left to the trait."

	| variables |
	variables := someVariables asIdentitySet.
	variables ifEmpty: [ ^ #(  ) ].
	^ (aClass withAllSubclasses flatCollect: [ :each |
			   {
				   each instanceSide.
				   each classSide } ]) flatCollect: [ :behavior |
			  behavior localMethods
				  collect: [ :method |
						  method -> ((method ast allChildren select: [ :node | node isVariable and: [ variables includes: node variable ] ])
							   collect: [ :node | node name ]
							   as: Set) ]
				  thenSelect: [ :each | each value isNotEmpty ] ]
]

{ #category : 'private - checking' }
MCPClassCommand >> refuseSlotsBelow: aBehavior [
	"Pharo finds a subclass whose layout holds no slots, inherited ones included, only after it has replaced the class."

	aBehavior allSubclasses detect: [ :each | (each classLayout class includesBehavior: PointerLayout) not ] ifFound: [ :each |
			RBRefactoringError signal: (String streamContents: [ :stream |
					 stream << 'With ' << each classLayout class name << ', the subclass ' << each name << ' can inherit no slots' ]) ]
]

{ #category : 'private - checking' }
MCPClassCommand >> refuseSlotsWith: aLayoutClass [
	"Pharo drops the slots of a class whose layout holds none without a word."

	(aLayoutClass includesBehavior: PointerLayout) ifTrue: [ ^ self ].
	RBRefactoringError signal:
		(String streamContents: [ :stream | stream << 'With ' << aLayoutClass name << ', the class can have no slots' ])
]

{ #category : 'private - checking' }
MCPClassCommand >> refuseSlotsWith: aLayoutClass losing: someSlotNames [
	"Pharo drops the slots of a class it gives a layout that holds none without a word, whether methods use them or not. So the call has to remove them itself, which names the methods using them."

	((aLayoutClass includesBehavior: PointerLayout) or: [ someSlotNames isEmpty ]) ifTrue: [ ^ self ].
	RBRefactoringError signal: (String streamContents: [ :stream |
				 stream << 'With ' << aLayoutClass name << ', the class can have no slots, and it has ' << (', ' join: someSlotNames sorted)
				 << '. Remove them in the same call' ])
]

{ #category : 'private - resolving' }
MCPClassCommand >> resolvedLayoutClassNamed: layoutName [

	layoutName ifNil: [ ^ nil ].
	^ MCPImageLookup classNamed: layoutName role: #layoutClass details: { (#class -> self className) }
]

{ #category : 'private - resolving' }
MCPClassCommand >> resolvedSharedPoolsNamed: someSharedPoolNames [

	^ someSharedPoolNames
		  collect: [ :each | MCPImageLookup classNamed: each role: #sharedPool details: { (#class -> self className) } ]
		  as: Array
]

{ #category : 'private - resolving' }
MCPClassCommand >> resolvedSuperclassNamed: aSuperclassName [

	^ MCPImageLookup classNamed: aSuperclassName role: #superclass details: { (#class -> self className) }
]

{ #category : 'private - resolving' }
MCPClassCommand >> resolvedTraitsNamed: someTraitNames [

	^ someTraitNames
		  collect: [ :each |
				  MCPImageLookup traitNamed: each details: {
						  (#class -> self className).
						  (#traits -> someTraitNames) } ]
		  as: Array
]

{ #category : 'private' }
MCPClassCommand >> restoreHierarchyOf: someClasses afterAbandonedInstallUnder: aSuperclass [
	"Pharo took a class it abandoned out of its superclass's subclasses, and listed there the new class it did not install, which the image does not hold under its name. Answers the names of the classes Pharo abandoned."

	| abandoned |
	abandoned := Set new.
	someClasses do: [ :each | each superclass addSubclass: each ].
	{ aSuperclass } , someClasses do: [ :each |
			each subclasses do: [ :subclass |
					(MCPImageLookup holds: subclass) ifFalse: [
							each removeSubclass: subclass.
							abandoned add: subclass name ] ] ].
	^ abandoned
]

{ #category : 'private' }
MCPClassCommand >> warnOfMethodsUsing: someVariables below: aClass [
	"Stop at a refactoring warning when methods at or below aClass use one of someVariables, which the change takes from them: Pharo would compile them again reading undeclared variables. Force goes past it, as it goes past a slot removal's."

	| uses |
	uses := ((self methodsUsing: someVariables below: aClass) collect: [ :each |
			         '{1}>>{2} ({3})' format: {
					         each key methodClass name.
					         each key selector.
					         (', ' join: each value sorted) } ]) sorted.
	uses ifEmpty: [ ^ self ].
	RBRefactoringWarning signal: (String streamContents: [ :stream |
				 stream << 'Methods use what this change takes away, and would read undeclared variables: '
				 << ('; ' join: (uses first: (uses size min: 5))).
				 uses size > 5 ifTrue: [ stream << ' and ' << (uses size - 5) printString << ' more' ].
				 stream nextPut: $. ])
]
