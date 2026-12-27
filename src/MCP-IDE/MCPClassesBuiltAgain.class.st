"
Tells the classes that a session made from those that Pharo only built again.

Pharo 13 builds a class again to change its definition, with the classes below it and, for a trait, those that use it. It logs each class it built as added, the changed one last, and then the change. The log reads as if all of them were new. A later Pharo logs only the change.

Pharo builds a class once for each way that leads from it to the changed one. When Low is below High, and both use the trait T, a slot added to T is logged as

	Low added, High added, Low added, T added, T modified

There are two ways from Low to T, its own use and the one of High, so two additions of Low say nothing of a new class. A third one before them does: a session made Low, then changed T.

It may also log that the changed class goes to _UnpackagedPackage, and then the class itself as added, in its package again:

	Low added, High modified, High added

Nobody moved High, and that addition of High is not a new class either.

I am given the code changes of one session in their order, and answer for each the additions that it explains:

	classesBuiltAgain := MCPClassesBuiltAgain new.
	changes do: [ :each | classesBuiltAgain additionsBuiltAgainFor: each ]

The last change above answers the four additions.

Pharo 13 goes through the users of a trait while it changes them, so it now and then builds one of them once more than that. Who knows which classes the image had at its save can tell me with savedNameBlock:. Such a class is new only after the session removed or renamed the one that had its name.
"
Class {
	#name : 'MCPClassesBuiltAgain',
	#superclass : 'Object',
	#traits : 'EpTCodeChangeVisitor',
	#classTraits : 'EpTCodeChangeVisitor classTrait',
	#instVars : [
		'additions',
		'namesInDefinitions',
		'lastDefinition',
		'additionsBuiltAgain',
		'freedNames',
		'savedNameBlock',
		'classesBeingBuilt'
	],
	#category : 'MCP-IDE-Queries',
	#package : 'MCP-IDE',
	#tag : 'Queries'
}

{ #category : 'private' }
MCPClassesBuiltAgain >> add: anAddition of: aClassDefinition [
	"The one that ends the building of a class needs no later change to explain it. It counts as well, as the change after it explains one: with one that the session made before, there is one too many."

	| name |
	name := anAddition behaviorAffectedName asString.
	(classesBeingBuilt includes: name) ifTrue: [
			classesBeingBuilt remove: name.
			additionsBuiltAgain add: anAddition ].
	(additions at: name ifAbsentPut: [ OrderedCollection new ]) add: anAddition.
	namesInDefinitions at: name put: (MCPLostClassChange classNamesIn: aClassDefinition).
	lastDefinition := aClassDefinition
]

{ #category : 'accessing' }
MCPClassesBuiltAgain >> additionsBuiltAgainFor: aChange [
	"The additions given before that Pharo logged only as it built classes again to make aChange. The one that ends the building of a class is answered for itself, and may be answered again for the change after it."

	additionsBuiltAgain := OrderedCollection new.
	aChange accept: self.
	^ additionsBuiltAgain
]

{ #category : 'private' }
MCPClassesBuiltAgain >> explainAdditionsBy: aClassDefinition [
	"A class was changed, and is as aClassDefinition now. Pharo built classes again for it when it logged that same definition as added just before. A class added more often than that explains is new, unless it was there at the save."

	| explainedNames isBuiltAgain wayCounts |
	isBuiltAgain := lastDefinition isNotNil and: [ MCPLostClassChange definition: lastDefinition readsAs: aClassDefinition ].
	lastDefinition := nil.
	isBuiltAgain ifFalse: [ ^ self ].
	wayCounts := Dictionary new.
	wayCounts at: aClassDefinition name asString put: 1.
	explainedNames := additions keys select: [ :each |
		                  (additions at: each) size <= (self waysFrom: each countedIn: wayCounts) or: [ self isThereSinceSave: each ] ].
	explainedNames do: [ :each | additionsBuiltAgain addAll: (additions removeKey: each) ]
]

{ #category : 'private' }
MCPClassesBuiltAgain >> freeName: aClassName [
	"The next class of that name is another one, and the names in the definitions given before may mean other classes from now on."

	freedNames add: aClassName asString.
	self startOver
]

{ #category : 'initialization' }
MCPClassesBuiltAgain >> initialize [

	super initialize.
	freedNames := Set new.
	savedNameBlock := [ :name | false ].
	self startOver
]

{ #category : 'testing' }
MCPClassesBuiltAgain >> isThereSinceSave: aClassName [

	^ (freedNames includes: aClassName) not and: [ savedNameBlock value: aClassName ]
]

{ #category : 'private' }
MCPClassesBuiltAgain >> noteBuildingOf: aClassDefinition from: anotherClassDefinition [
	"A change made aClassDefinition of anotherClassDefinition. When it took the class out of its package, Pharo 13 is building the class again, and logs it as added once that is done."

	(MCPLostClassChange source: aClassDefinition definition leavesPackageOf: anotherClassDefinition definition) ifTrue: [
		classesBeingBuilt add: aClassDefinition name asString ]
]

{ #category : 'initialization' }
MCPClassesBuiltAgain >> savedNameBlock: aBlock [
	"aBlock answers whether the image had a class of the name given at its save."

	savedNameBlock := aBlock
]

{ #category : 'private' }
MCPClassesBuiltAgain >> startOver [
	"No addition given before can be explained by a later change."

	additions := Dictionary new.
	namesInDefinitions := Dictionary new.
	classesBeingBuilt := Set new.
	lastDefinition := nil
]

{ #category : 'visitor' }
MCPClassesBuiltAgain >> visitBehaviorNameChange: aChange [

	self freeName: aChange oldName
]

{ #category : 'visitor' }
MCPClassesBuiltAgain >> visitClassAddition: aChange [

	self add: aChange of: aChange classAdded
]

{ #category : 'visitor' }
MCPClassesBuiltAgain >> visitClassModification: aChange [

	self noteBuildingOf: aChange newClass from: aChange oldClass.
	self explainAdditionsBy: aChange newClass
]

{ #category : 'visitor' }
MCPClassesBuiltAgain >> visitClassRemoval: aChange [

	self freeName: aChange behaviorAffectedName
]

{ #category : 'visitor' }
MCPClassesBuiltAgain >> visitCodeChange: aChange [
	"Any other change explains no addition. Pharo 13 logs a new tag among the classes it builds again."

	
]

{ #category : 'visitor' }
MCPClassesBuiltAgain >> visitTraitAddition: aChange [

	self add: aChange of: aChange traitAdded
]

{ #category : 'visitor' }
MCPClassesBuiltAgain >> visitTraitModification: aChange [
	"A change to the class side is logged with the definition of that side, which holds the one of the trait."

	self noteBuildingOf: aChange newTrait instanceSide from: aChange oldTrait instanceSide.
	self explainAdditionsBy: aChange newTrait instanceSide
]

{ #category : 'visitor' }
MCPClassesBuiltAgain >> visitTraitRemoval: aChange [

	self freeName: aChange behaviorAffectedName
]

{ #category : 'private' }
MCPClassesBuiltAgain >> waysFrom: aClassName countedIn: wayCounts [
	"How many ways lead from the class to the changed one, through superclasses and traits. wayCounts keeps the counts known so far. A class counts 0 while its own ways are counted, as its definition may name it."

	^ wayCounts at: aClassName ifAbsent: [
			  wayCounts at: aClassName put: 0.
			  wayCounts at: aClassName put: ((namesInDefinitions at: aClassName ifAbsent: [ #(  ) ])
					   inject: 0
					   into: [ :sum :each | sum + (self waysFrom: each countedIn: wayCounts) ]) ]
]
