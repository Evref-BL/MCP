"
The classes that the lost sessions renamed, each an MCPLostRenamedClass, for the changes of one reading to share.

I say which class of the image a lost change is about, as a name alone does not tell it. After a crash the image has Foo and Bar. The lost sessions renamed Foo to OldFoo, then Bar to Foo:

	renamedClasses imageClassNamed: 'Foo'	""nil: the Foo of the image is the class that becomes OldFoo""
	(renamedClasses named: 'Foo') imageClass	""the Bar of the image""

Once both renamings are restored, both answer the class that was Bar.

I visit the changes of the session in progress, to know the names it gave to classes of its own. A class it made and named Bar is not the one the lost sessions renamed.
"
Class {
	#name : 'MCPLostRenamedClasses',
	#superclass : 'Object',
	#traits : 'EpTCodeChangeVisitor',
	#classTraits : 'EpTCodeChangeVisitor classTrait',
	#instVars : [
		'renamedClasses',
		'takenNames',
		'freedNames',
		'justTakenNames'
	],
	#category : 'MCP-IDE-Queries',
	#package : 'MCP-IDE',
	#tag : 'Queries'
}

{ #category : 'adding' }
MCPLostRenamedClasses >> addSavedAs: aClassName [
	"The class the image had as aClassName at the save, for the caller to say its new name."

	| renamedClass |
	renamedClass := MCPLostRenamedClass savedName: aClassName among: self.
	renamedClasses add: renamedClass.
	^ renamedClass
]

{ #category : 'restoring' }
MCPLostRenamedClasses >> findClasses [
	"Know each class the image still has under its saved name, before another one takes that name."

	renamedClasses do: [ :each | each savedClass ]
]

{ #category : 'restoring' }
MCPLostRenamedClasses >> freeName: aClassName [
	"Have the renamed class that the image has as aClassName, if any, give that name away."

	self class environment
		at: aClassName asSymbol
		ifPresent: [ :class | renamedClasses detect: [ :each | each leavesNameOf: class ] ifFound: [ :each | each giveNameAway ] ]
]

{ #category : 'restoring' }
MCPLostRenamedClasses >> freeNameFrom: aClassName [
	"aClassName, or the first of aClassName2, aClassName3... that no class has."

	| index name |
	name := aClassName.
	index := 1.
	[ self class environment includesKey: name asSymbol ] whileTrue: [
			index := index + 1.
			name := aClassName , index printString ].
	^ name
]

{ #category : 'testing' }
MCPLostRenamedClasses >> hasInImage: aClass [

	^ (self class environment at: aClass name asSymbol ifAbsent: [ nil ]) == aClass
]

{ #category : 'reading' }
MCPLostRenamedClasses >> hasNamesOfEarlierSessions [
	"Whether the session being read knows a class by another name than its last one."

	^ renamedClasses anySatisfy: [ :each | each newName isNotNil and: [ each nameInSession ~= each newName ] ]
]

{ #category : 'testing' }
MCPLostRenamedClasses >> hasRestored: aNameChange [
	"Whether aNameChange, which the session in progress just logged, gave a class the name the lost sessions gave it."

	| renamedClass |
	renamedClass := (self named: aNameChange newName asString) ifNil: [ ^ false ].
	^ self class environment at: aNameChange newName asSymbol ifPresent: [ :class | renamedClass isClass: class ] ifAbsent: [ false ]
]

{ #category : 'testing' }
MCPLostRenamedClasses >> hasTaken: aClassName [
	"Whether the session in progress gave that name to a class, one it made or one it renamed."

	^ takenNames includes: aClassName
]

{ #category : 'accessing' }
MCPLostRenamedClasses >> imageClassNamed: aClassName [
	"The class of the image that a lost change means by aClassName, nil when the image lacks it. A class the lost sessions renamed keeps its saved name until its renaming is restored, and is not the one meant by that name."

	(self isLeavingName: aClassName) ifTrue: [ ^ nil ].
	^ self class environment at: aClassName asSymbol ifAbsent: [ nil ]
]

{ #category : 'accessing' }
MCPLostRenamedClasses >> imageClassSavedAs: aClassName [
	"The class the image had as aClassName at the save, nil when it has none under that name, or another one: one that the session in progress made, or a renamed one."

	(self hasTaken: aClassName) ifTrue: [ ^ nil ].
	self class environment
		at: aClassName asSymbol
		ifPresent: [ :class | (renamedClasses anySatisfy: [ :each | each isClass: class ]) ifFalse: [ ^ class ] ].
	^ nil
]

{ #category : 'testing' }
MCPLostRenamedClasses >> imageHasClassNamed: aClassName below: anotherClassName [
	"Whether the image has both classes from the save, the first one below the other, by the names the lost sessions gave them so far."

	| class superclass |
	class := (self savedClassNamed: aClassName) ifNil: [ ^ false ].
	superclass := (self savedClassNamed: anotherClassName) ifNil: [ ^ false ].
	^ class inheritsFrom: superclass
]

{ #category : 'initialization' }
MCPLostRenamedClasses >> initialize [

	super initialize.
	renamedClasses := OrderedCollection new.
	takenNames := Set new.
	freedNames := Set new.
	justTakenNames := Set new
]

{ #category : 'testing' }
MCPLostRenamedClasses >> isEmpty [

	^ renamedClasses isEmpty
]

{ #category : 'testing' }
MCPLostRenamedClasses >> isLeavingName: aClassName [
	"Whether the image has under that name a class that the lost sessions renamed, and whose renaming is not restored."

	self class environment
		at: aClassName asSymbol
		ifPresent: [ :class | ^ renamedClasses anySatisfy: [ :each | each leavesNameOf: class ] ].
	^ false
]

{ #category : 'reading' }
MCPLostRenamedClasses >> lastNameOf: aClassName [
	"The name the lost sessions gave last to the class that the session being read knows by aClassName: another one only when an earlier session renamed the class."

	^ renamedClasses
		  detect: [ :each | each nameInSession = aClassName ]
		  ifFound: [ :each | each newName ifNil: [ aClassName ] ]
		  ifNone: [ aClassName ]
]

{ #category : 'accessing' }
MCPLostRenamedClasses >> named: aClassName [
	"The renamed class that the lost sessions left with that name, nil when there is none."

	^ renamedClasses detect: [ :each | each newName = aClassName ] ifNone: [ nil ]
]

{ #category : 'restoring' }
MCPLostRenamedClasses >> restoreName: aClassName [
	"Have the image mean by aClassName the class the lost sessions left with that name, when it has it."

	| renamedClass |
	renamedClass := self named: aClassName.
	(renamedClass isNotNil and: [ renamedClass imageClass isNotNil ])
		ifTrue: [ renamedClass restoreNameOf: renamedClass imageClass ]
		ifFalse: [ self freeName: aClassName ]
]

{ #category : 'accessing' }
MCPLostRenamedClasses >> savedClassNamed: aClassName [
	"The class the image had at the save, and that the lost sessions, as read so far, left with that name. Nil when it has none."

	^ (self named: aClassName) ifNil: [ self imageClassSavedAs: aClassName ] ifNotNil: [ :renamedClass | renamedClass savedClass ]
]

{ #category : 'reading' }
MCPLostRenamedClasses >> startSession [
	"The next session to read started from the save too, and knows nothing of the names an earlier one gave."

	renamedClasses do: [ :each | each startSession ]
]

{ #category : 'private - recording' }
MCPLostRenamedClasses >> takeNameOf: aClassDefinition [
	"The session in progress made a class of its own under that name. When it had not freed the name before, the class may be one that Pharo 13 built again, as visitClassModification: tells."

	| name |
	name := aClassDefinition name asString.
	((takenNames includes: name) or: [ freedNames includes: name ])
		ifTrue: [ justTakenNames remove: name ifAbsent: [ ] ]
		ifFalse: [ justTakenNames add: name ].
	takenNames add: name
]

{ #category : 'visitor' }
MCPLostRenamedClasses >> visitBehaviorNameChange: aChange [

	justTakenNames removeAll.
	freedNames add: aChange oldName asString.
	takenNames add: aChange newName asString
]

{ #category : 'visitor' }
MCPLostRenamedClasses >> visitClassAddition: aChange [

	self takeNameOf: aChange classAdded
]

{ #category : 'visitor' }
MCPLostRenamedClasses >> visitClassModification: aChange [
	"Pharo 13 builds a class and its subclasses again to change its slots, and logs each one it built as added just before it logs the change: those keep their names, and take none."

	self class environment at: aChange newClass name asSymbol ifPresent: [ :changedClass |
			justTakenNames do: [ :each |
					self class environment
						at: each asSymbol
						ifPresent: [ :class | (class includesBehavior: changedClass) ifTrue: [ takenNames remove: each ] ] ] ].
	justTakenNames removeAll
]

{ #category : 'visitor' }
MCPLostRenamedClasses >> visitClassRemoval: aChange [

	justTakenNames removeAll.
	freedNames add: aChange classRemoved name asString
]

{ #category : 'visitor' }
MCPLostRenamedClasses >> visitCodeChange: aChange [
	"Any other change gives no name to a class."

	justTakenNames removeAll
]

{ #category : 'visitor' }
MCPLostRenamedClasses >> visitTraitAddition: aChange [

	self takeNameOf: aChange traitAdded
]

{ #category : 'visitor' }
MCPLostRenamedClasses >> visitTraitRemoval: aChange [

	justTakenNames removeAll.
	freedNames add: aChange traitRemoved name asString
]

{ #category : 'accessing' }
MCPLostRenamedClasses >> waitingFor: aClassName [
	"The renamed class the image still has as aClassName, its name at the save, nil when there is none."

	^ renamedClasses detect: [ :each | each isWaitingFor: aClassName ] ifNone: [ nil ]
]
