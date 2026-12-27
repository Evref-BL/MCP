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
		'justTakenNames',
		'classesBuiltAgain',
		'loadedNames'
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

{ #category : 'reading' }
MCPLostRenamedClasses >> endInSession: aClassName [
	"The session being read removed the class that it knew by aClassName."

	renamedClasses detect: [ :each | each nameInSession = aClassName ] ifFound: [ :each | each endInSession ]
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

	^ self nameFrom: aClassName suchThat: [ :name | (self class environment includesKey: name asSymbol) not ]
]

{ #category : 'reading' }
MCPLostRenamedClasses >> freshNameFrom: aClassName besides: someClassNames [
	"aClassName, or the first of aClassName2, aClassName3... that no class had at the save, that the lost sessions gave to none, and that someClassNames does not include. It is the same one at each reading."

	^ self
		  nameFrom: aClassName
		  suchThat: [ :name | (self hadAtSave: name) not and: [ (self named: name) isNil and: [ (someClassNames includes: name) not ] ] ]
]

{ #category : 'testing' }
MCPLostRenamedClasses >> hadAtSave: aClassName [
	"Whether the image had a class of that name at its save. When the session in progress gave the name to a class of its own, or loaded a class of that name, that one hides it, and the answer is false."

	((self hasTaken: aClassName) or: [ loadedNames includes: aClassName ]) ifTrue: [ ^ false ].
	^ (freedNames includes: aClassName) or: [ self class environment includesKey: aClassName asSymbol ]
]

{ #category : 'testing' }
MCPLostRenamedClasses >> hasInImage: aClass [

	^ (self class environment at: aClass name asSymbol ifAbsent: [ nil ]) == aClass
]

{ #category : 'reading' }
MCPLostRenamedClasses >> hasNamesOfEarlierSessions [
	"Whether the session being read knows a class by another name than its last one."

	^ renamedClasses anySatisfy: [ :each | each nameInSession isNotNil and: [ each nameInSession ~= each newName ] ]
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

{ #category : 'accessing' }
MCPLostRenamedClasses >> imageNameOf: aClassName [
	"The name the image gives now to the class it had as aClassName at the save: another one once its renaming is restored."

	| renamedClass |
	renamedClass := renamedClasses detect: [ :each | each savedName = aClassName ] ifNone: [ ^ aClassName ].
	^ renamedClass savedClass ifNil: [ aClassName ] ifNotNil: [ :class | class name asString ]
]

{ #category : 'initialization' }
MCPLostRenamedClasses >> initialize [

	super initialize.
	renamedClasses := OrderedCollection new.
	takenNames := Set new.
	freedNames := Set new.
	loadedNames := Set new.
	justTakenNames := Set new.
	classesBuiltAgain := MCPClassesBuiltAgain new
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
	"The name the lost sessions gave last to the class that the session being read knows by aClassName: another one only when an earlier session renamed the class, or removed it before another class took its name."

	^ renamedClasses detect: [ :each | each nameInSession = aClassName ] ifFound: [ :each | each newName ] ifNone: [ aClassName ]
]

{ #category : 'private - naming' }
MCPLostRenamedClasses >> nameFrom: aClassName suchThat: aBlock [

	| index name |
	name := aClassName.
	index := 1.
	[ aBlock value: name ] whileFalse: [
			index := index + 1.
			name := aClassName , index printString ].
	^ name
]

{ #category : 'accessing' }
MCPLostRenamedClasses >> named: aClassName [
	"The renamed class that the lost sessions left with that name, nil when there is none."

	^ renamedClasses detect: [ :each | each newName = aClassName ] ifNone: [ nil ]
]

{ #category : 'updating' }
MCPLostRenamedClasses >> noteNameLoadedBy: aChange [
	"A load of the session in progress made aChange. Pharo 13 logs a saved class that the load only built again as added too, and nothing tells it from one that the load brought. It counts as brought: a lost change to it is then named without need, where the other way a lost class would be left out without a word. A name that the session had freed was there at the save for sure."

	| name |
	aChange mcpAddsClass ifFalse: [ ^ self ].
	name := aChange behaviorAffectedName asString.
	(freedNames includes: name) ifFalse: [ loadedNames add: name ]
]

{ #category : 'updating' }
MCPLostRenamedClasses >> noteNameTakenBy: aChange [
	"The session in progress made aChange, a code change. The classes that Pharo 13 only built again for it keep their names, and took none."

	(classesBuiltAgain additionsBuiltAgainFor: aChange) do: [ :each |
			| name |
			name := each behaviorAffectedName asString.
			(justTakenNames includes: name) ifTrue: [
					justTakenNames remove: name.
					takenNames remove: name ] ].
	aChange accept: self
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

{ #category : 'reading' }
MCPLostRenamedClasses >> startSession [
	"The next session to read started from the save too, and knows nothing of the names an earlier one gave."

	renamedClasses do: [ :each | each startSession ]
]

{ #category : 'private - recording' }
MCPLostRenamedClasses >> takeNameOf: aClassDefinition [
	"The session in progress made a class of its own under that name, or Pharo 13 only built the class again, which a later change tells. It is a new one for sure when the session had freed the name before."

	| name |
	name := aClassDefinition name asString.
	((takenNames includes: name) or: [ freedNames includes: name ]) ifFalse: [ justTakenNames add: name ].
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
MCPLostRenamedClasses >> visitClassRemoval: aChange [

	justTakenNames removeAll.
	freedNames add: aChange classRemoved name asString
]

{ #category : 'visitor' }
MCPLostRenamedClasses >> visitCodeChange: aChange [
	"Any other change gives no name to a class."

	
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
