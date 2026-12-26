"
One element the sessions since the image's last save changed, and the image may have lost: a method, a class definition or a class comment.

It keeps two states of the element, as Epicea recorded them. The saved state is what the element was at the save, the old side of the first change those sessions made to it; the target state is what their last change made it. A state is nil where the element did not exist. Comparing both with the image tells a lost change (the image still holds the saved state) from one the image holds already, and from a conflict, where the image changed the element since and restoring would discard that.

The element is of a class the image may have under another name. When the lost sessions renamed Foo to Bar and then made another Foo, the image still has the first one as Foo. A change to Bar finds it there, through the MCPLostRenamedClass it holds. A change to the new Foo does not: the MCPLostRenamedClasses that all the changes share tells that the Foo of the image is the class that becomes Bar.

A subclass says how its kind of element is found in the image, compared and installed.
"
Class {
	#name : 'MCPLostChange',
	#superclass : 'Object',
	#instVars : [
		'savedState',
		'targetState',
		'position',
		'knowsSavedState',
		'isSuperseded',
		'packageName',
		'isChangedInSessionInProgress',
		'affectedClassName',
		'renamedClass',
		'renamedClasses'
	],
	#category : 'MCP-IDE-Queries',
	#package : 'MCP-IDE',
	#tag : 'Queries'
}

{ #category : 'instance creation' }
MCPLostChange class >> className: aClassName saved: aState [
	"The change to the definition or the comment of aClassName, which was aState at the save, nil when there was none."

	^ self new
		  setClassName: aClassName;
		  savedState: aState;
		  yourself
]

{ #category : 'testing' }
MCPLostChange class >> isAbstract [

	^ self = MCPLostChange
]

{ #category : 'restoring' }
MCPLostChange >> addDefinitionTo: classChangesByName [
	"Only a class definition counts towards the order of the others."

	
]

{ #category : 'converting' }
MCPLostChange >> addTargetTo: aDictionary [
	"Put in aDictionary what restoring installs, as text."

	self subclassResponsibility
]

{ #category : 'accessing' }
MCPLostChange >> affectedClassName [
	"The class the element is or belongs to, by its instance-side name."

	^ affectedClassName
]

{ #category : 'converting' }
MCPLostChange >> asDictionary [
	"What the element is, what the lost change did, and what restoring installs; for a conflict, why, and the version restoring would replace."

	| data |
	data := Dictionary new.
	data at: #element put: self element.
	data at: #change put: self changeDescription.
	self addTargetTo: data.
	self isChangedSinceSave ifTrue: [
			data at: #conflict put: self conflictReason.
			self imageVersionIfPresent: [ :version | data at: #inImage put: version ] ifAbsent: [ ] ].
	^ data
]

{ #category : 'updating' }
MCPLostChange >> beChangedInSessionInProgress [
	"The session in progress changed the element after this lost change: the image went on without it."

	isChangedInSessionInProgress := true
]

{ #category : 'updating' }
MCPLostChange >> becomes: aState at: anInteger [
	"A later change: the element is now aState, as the anInteger-th entry read made it."

	targetState := aState.
	position := anInteger.
	isSuperseded := false
]

{ #category : 'testing' }
MCPLostChange >> bringsAClass [
	"Whether restoring the change gives the image a class of a name it did not have at the save."

	^ false
]

{ #category : 'accessing' }
MCPLostChange >> changeDescription [
	"What the lost change did to the element since the save, such as method added."

	^ self subclassResponsibility
]

{ #category : 'converting' }
MCPLostChange >> conflictReason [
	"Why restoring would lose something, for a change the image made since its save."

	^ self
		  imageVersionIfPresent: [ :version | 'The image changed it since it was saved: restoring discards that change.' ]
		  ifAbsent: [ 'The image removed it since it was saved: restoring brings it back.' ]
]

{ #category : 'accessing' }
MCPLostChange >> element [
	"How the element is named, as restoring takes it: Foo>>bar, Foo class>>bar, or Foo for a class's definition and its comment alike."

	^ self affectedClassName
]

{ #category : 'private - image' }
MCPLostChange >> imageClassIfPresent: presentBlock ifAbsent: absentBlock [
	"The class goes by the name it was saved under until its renaming is restored, and another that took this name is not in the image until then."

	| class |
	class := renamedClass ifNil: [ renamedClasses imageClassNamed: affectedClassName ] ifNotNil: [ renamedClass imageClass ].
	^ class ifNil: [ absentBlock value ] ifNotNil: [ presentBlock value: class ]
]

{ #category : 'testing' }
MCPLostChange >> imageHolds: aState [
	"Whether the element is in the image as aState records it, or missing from it when aState is nil."

	^ self subclassResponsibility
]

{ #category : 'testing' }
MCPLostChange >> imageHoldsSavedState [
	"Whether the image still holds the element as it was saved, which restoring may replace without losing anything."

	^ self imageHolds: savedState
]

{ #category : 'testing' }
MCPLostChange >> imageLacksNeededClass [

	^ self imageClassIfPresent: [ :class | false ] ifAbsent: [ true ]
]

{ #category : 'testing' }
MCPLostChange >> imageLacksSavedClass [
	"The element was there at its first change and its class is not in the image: a load brought the class after the save, or the image removed it since."

	^ savedState isNotNil and: [ self imageLacksNeededClass ]
]

{ #category : 'converting' }
MCPLostChange >> imageVersionIfPresent: presentBlock ifAbsent: absentBlock [
	"The element as the image has it now, as text: a method's source, a class's definition, a comment."

	^ self subclassResponsibility
]

{ #category : 'initialization' }
MCPLostChange >> initialize [

	super initialize.
	knowsSavedState := true.
	isSuperseded := false.
	isChangedInSessionInProgress := false
]

{ #category : 'testing' }
MCPLostChange >> isChangedSinceSave [
	"The image holds the element not as the lost change made it, and the session in progress changed it, or the image holds it not as it was saved either: something changed it since the save, and restoring would discard that. The session in progress counts even where it put the element back as it was saved, as removing what a lost session added does. An element whose class the image lacks was not changed: it went with the class."

	self isInImage ifTrue: [ ^ false ].
	isChangedInSessionInProgress ifTrue: [ ^ true ].
	^ knowsSavedState and: [ self imageHoldsSavedState not and: [ self imageLacksSavedClass not ] ]
]

{ #category : 'testing' }
MCPLostChange >> isInImage [
	"Whether the image already holds what the last change made, so nothing is lost."

	^ self imageHolds: targetState
]

{ #category : 'testing' }
MCPLostChange >> isLostWithoutConflict [
	"The image lacks what the last change made, and has not changed the element since its save: nothing replaced the work, and restoring it discards nothing."

	^ self isInImage not and: [ self isChangedSinceSave not ]
]

{ #category : 'testing' }
MCPLostChange >> isNamedBy: anElementName [

	^ self element = anElementName
]

{ #category : 'testing' }
MCPLostChange >> isOfAClassNamedOtherwiseInImage [
	"Whether the image still has the class under another name than its last one, so that what happens there under this name is about another class."

	^ self imageClassIfPresent: [ :class | class name asString ~= affectedClassName ] ifAbsent: [ false ]
]

{ #category : 'testing' }
MCPLostChange >> isOfARenamedClass [
	"Whether the change is to a class that was there at the save, or that a load brought since, and that the lost sessions renamed."

	^ renamedClass isNotNil
]

{ #category : 'testing' }
MCPLostChange >> isSuperseded [

	^ isSuperseded
]

{ #category : 'restoring' }
MCPLostChange >> neededClassName [
	"The class the image must have before the change can be restored, by the name it was saved under, nil for none."

	^ renamedClass ifNil: [ affectedClassName ] ifNotNil: [ renamedClass savedName ]
]

{ #category : 'restoring' }
MCPLostChange >> neededPackageName [
	"The package that holds the class the change needs, nil when the change does not tell."

	^ packageName
]

{ #category : 'accessing' }
MCPLostChange >> packageName [
	"The package the last change to the element was made in, nil for code in no package."

	^ packageName
]

{ #category : 'updating' }
MCPLostChange >> packageName: aPackageName [

	packageName := aPackageName
]

{ #category : 'accessing' }
MCPLostChange >> position [
	"Which entry read made the last change, counting across the sessions in the order they were written."

	^ position
]

{ #category : 'updating' }
MCPLostChange >> renameClassTo: aClassName [
	"A lost session renamed the class: the element goes by the new name."

	affectedClassName := aClassName asString
]

{ #category : 'updating' }
MCPLostChange >> renamedClass: aRenamedClass [
	"What tells the class in the image, nil when no lost session renamed it since the save."

	renamedClass := aRenamedClass
]

{ #category : 'initialization' }
MCPLostChange >> renamedClasses: someRenamedClasses [
	"Every class the lost sessions renamed, which the changes of one reading share: one of them may have in the image the name of the class of this change."

	renamedClasses := someRenamedClasses
]

{ #category : 'restoring' }
MCPLostChange >> restoreDepthAmong: classChangesByName [
	"Where the change goes within its phase, before its position: only a class definition depends on another change of its phase."

	^ 0
]

{ #category : 'restoring' }
MCPLostChange >> restoreIfImpossible: aBlock [
	"Install what the last change made, exactly as Epicea recorded it, or evaluate aBlock with the reason it cannot be."

	self subclassResponsibility
]

{ #category : 'restoring' }
MCPLostChange >> restorePhase [
	"Changes restore in phases, so each finds what it needs: definitions, traits first, then comments, methods, method removals and class removals last."

	^ self subclassResponsibility
]

{ #category : 'initialization' }
MCPLostChange >> savedState: aState [

	savedState := aState
]

{ #category : 'initialization' }
MCPLostChange >> savedStateIsUnknown [
	"The first change read records the element after it and not before, as a move to another package does: no conflict can be told."

	knowsSavedState := false
]

{ #category : 'initialization' }
MCPLostChange >> setClassName: aClassName [

	affectedClassName := aClassName asString
]

{ #category : 'restoring' }
MCPLostChange >> shouldRestoreBefore: aLostChange among: classChangesByName [
	"By phase, then by what the phase needs first, then in the order the changes were made."

	| depth otherDepth |
	self restorePhase = aLostChange restorePhase ifFalse: [ ^ self restorePhase < aLostChange restorePhase ].
	depth := self restoreDepthAmong: classChangesByName.
	otherDepth := aLostChange restoreDepthAmong: classChangesByName.
	depth = otherDepth ifFalse: [ ^ depth < otherDepth ].
	^ position < aLostChange position
]

{ #category : 'updating' }
MCPLostChange >> supersede [
	"Removing the element's class removes the element with it, so restoring the class removal restores this change too, until a later change makes the element again."

	isSuperseded := true
]
