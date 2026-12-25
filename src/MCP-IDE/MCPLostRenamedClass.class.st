"
One class that the lost sessions renamed: the name it had at the save and the last name they gave it. The new name is nil when they removed the class and then renamed another one to that name.

Several sessions may have started from the same save, one after the other. Each one had the class under its saved name at first, whatever name an earlier one gave it, so I also know the name it has in the session being read.

I keep the class itself once I find it in the image under its saved name, so I still know it when another class takes that name. I may find it late: when a load brought the class after the save, the image has it only once that load is done again.

I give the class its new name. When another renamed class still has that name, that one gives it away first. For two classes that exchanged their names, A and B:

	(renamedClasses named: 'B') restoreNameOf: a

B has to become A first, so a becomes ARenamed for a moment, then B becomes A, then a becomes B.
"
Class {
	#name : 'MCPLostRenamedClass',
	#superclass : 'Object',
	#instVars : [
		'savedName',
		'newName',
		'savedClass',
		'renamedClasses',
		'isBeingRenamed',
		'nameInSession'
	],
	#category : 'MCP-IDE-Queries',
	#package : 'MCP-IDE',
	#tag : 'Queries'
}

{ #category : 'instance creation' }
MCPLostRenamedClass class >> savedName: aClassName among: someRenamedClasses [
	"The class the image had as aClassName at the save. someRenamedClasses is the MCPLostRenamedClasses it is part of."

	^ self new
		  setSavedName: aClassName among: someRenamedClasses;
		  yourself
]

{ #category : 'restoring' }
MCPLostRenamedClass >> giveNameAway [
	"Another class needs the name this one has in the image. A class that waits for that other one, as when they exchanged their names, takes a name of its own meanwhile. So does one that the lost sessions removed: its removal is a change of its own, restored after the others."

	(newName isNil or: [ isBeingRenamed ])
		ifTrue: [ savedClass rename: (renamedClasses freeNameFrom: savedName , 'Renamed') ]
		ifFalse: [ self restoreNameOf: savedClass ]
]

{ #category : 'accessing' }
MCPLostRenamedClass >> imageClass [
	"The class in the image, whichever of its names it has there, nil when the image lacks it. The session in progress may have made a class under the new name, which is then the one meant."

	| class |
	class := newName ifNotNil: [ renamedClasses imageClassNamed: newName ].
	(class isNotNil and: [ renamedClasses hasTaken: newName ]) ifTrue: [ ^ class ].
	^ self savedClass ifNil: [ class ]
]

{ #category : 'testing' }
MCPLostRenamedClass >> isClass: aClass [
	"Whether aClass is the one found in the image for this one."

	^ savedClass == aClass
]

{ #category : 'testing' }
MCPLostRenamedClass >> isWaitingFor: aClassName [
	"Whether the image has the class under that name, the one it had at the save, and its renaming is not restored."

	^ savedName = aClassName and: [
		  savedName ~= newName and: [ self savedClass isNotNil and: [ savedClass name asString = savedName ] ] ]
]

{ #category : 'testing' }
MCPLostRenamedClass >> leavesNameOf: aClass [
	"Whether aClass is this one, and has not yet the name the lost sessions gave it: the name it has now is for another."

	^ (self isClass: aClass) and: [ aClass name asString ~= newName ]
]

{ #category : 'accessing' }
MCPLostRenamedClass >> nameInSession [

	^ nameInSession
]

{ #category : 'accessing' }
MCPLostRenamedClass >> newName [
	"The last name the lost sessions gave the class, nil when another class took it once they removed this one."

	^ newName
]

{ #category : 'updating' }
MCPLostRenamedClass >> newName: aClassName [
	"A lost session gave the class that name, the last one so far."

	newName := aClassName.
	nameInSession := aClassName
]

{ #category : 'restoring' }
MCPLostRenamedClass >> restoreNameOf: aClass [
	"Give aClass, the one in the image for this one, the name the lost sessions gave it."

	aClass name asString = newName ifTrue: [ ^ self ].
	savedClass := aClass.
	isBeingRenamed := true.
	[
		renamedClasses freeName: newName.
		aClass rename: newName ] ensure: [ isBeingRenamed := false ]
]

{ #category : 'accessing' }
MCPLostRenamedClass >> savedClass [
	"The class the image had at the save, nil when it lacks it. Once found, it is known by itself: another one may have its saved name later. Removed and loaded again, it is another class."

	(savedClass isNotNil and: [ renamedClasses hasInImage: savedClass ]) ifFalse: [
		savedClass := renamedClasses imageClassSavedAs: savedName ].
	^ savedClass
]

{ #category : 'accessing' }
MCPLostRenamedClass >> savedName [

	^ savedName
]

{ #category : 'initialization' }
MCPLostRenamedClass >> setSavedName: aClassName among: someRenamedClasses [

	savedName := aClassName.
	renamedClasses := someRenamedClasses.
	isBeingRenamed := false
]

{ #category : 'updating' }
MCPLostRenamedClass >> startSession [
	"The next session to read started from the save, where the class has its saved name."

	nameInSession := savedName
]
