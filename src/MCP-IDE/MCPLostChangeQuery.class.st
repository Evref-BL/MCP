"
Finds what the sessions since the image's last save changed and the image lacks, after a crash or a stop without saving.

The session store keeps, in the saved image, the reference of the last entry logged before the save, and each session writes a file of its own whose first entry follows that reference: the save point. Every session started from one save follows the same save point, so they do not chain to one another. The changes lost are those the saved session wrote after its save point, in its own file, then those of every other session file whose first entry follows the save point, oldest first. EpLostChangesDetector, which Pharo runs at startup, sees only the first part. A save that does not quit logs a snapshot in the session in progress, the save point from then on: the image saved went on without what earlier sessions lost.

Each file is read once, and only from the save point on, the session in progress's own first: it says where the save point is, and which elements the image changed since, whose lost changes it went on without. Visiting the entries keeps one MCPLostChange per method, class definition and class comment, so the result is the net change of each element, not every step towards it. A class renamed goes on under its new name, with the changes made to it before. What a load changed is left out, as the files it loaded hold it; changes made afterwards to a class it brought need that load again, which changesNeedingALoadAmong: tells. MCPSessionLostChanges keeps the reading of the session in progress for the image session.
"
Class {
	#name : 'MCPLostChangeQuery',
	#superclass : 'Object',
	#traits : 'EpTCodeChangeVisitor',
	#classTraits : 'EpTCodeChangeVisitor classTrait',
	#instVars : [
		'currentFile',
		'savePoint',
		'methodChanges',
		'classChanges',
		'commentChanges',
		'position',
		'files',
		'warnings',
		'changes',
		'changedInSessionInProgress',
		'loadsInProgress',
		'renamedClasses',
		'renamingsInSession'
	],
	#category : 'MCP-IDE-Queries',
	#package : 'MCP-IDE',
	#tag : 'Queries'
}

{ #category : 'instance creation' }
MCPLostChangeQuery class >> log: anEpLog file: aFileReference [
	"The changes lost by the sessions that started from the save anEpLog, the session in progress, started from. aFileReference is the file it writes, among those of the other sessions."

	^ self new
		  setLog: anEpLog file: aFileReference;
		  yourself
]

{ #category : 'instance creation' }
MCPLostChangeQuery class >> ofSessionInProgress [
	"The changes the image running now lost: those of the sessions since its last save, as MCPSessionLostChanges keeps them for the image session."

	^ MCPSessionLostChanges current query
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> addElementOf: anEvent toChanged: someElementNames orAdded: someClassNames [

	self elementNameOf: anEvent ifPresent: [ :name |
			(anEvent mcpAddsClass
				 ifTrue: [ someClassNames ]
				 ifFalse: [ someElementNames ]) add: name ]
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> behaviorNameOf: aChange [
	"The name of the class that aChange is about, with ' class' for a class side."

	| behaviorName |
	behaviorName := aChange behaviorAffectedName asString.
	^ (self classNameOf: aChange) , (behaviorName allButFirst: (MCPImageLookup baseNameOf: behaviorName) size)
]

{ #category : 'accessing' }
MCPLostChangeQuery >> changes [
	"The last change to each element, in the order they were made, but for the members of a class a later change removed."

	^ changes ifNil: [ changes := self readChanges ]
]

{ #category : 'accessing' }
MCPLostChangeQuery >> changesNeedingALoadAmong: someLostChanges [
	"Those that need a class neither the image nor the lost sessions give: a load brought it after the save, and the history does not hold what a load brings. A class the session in progress removed is not waited for. A new class that took the name of a renamed one is not the class the changes to that one need."

	| broughtNames |
	broughtNames := someLostChanges select: [ :each | each bringsAClass ] thenCollect: [ :each | each affectedClassName ].
	^ someLostChanges select: [ :each |
			  each imageLacksNeededClass and: [
					  (changedInSessionInProgress includes: each neededClassName) not and: [
						  each isOfARenamedClass or: [ (broughtNames includes: each neededClassName) not ] ] ] ]
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> classChangeNamed: aClassName saved: aClassDefinition [

	^ self ofItsClass: ((MCPLostClassChange className: aClassName saved: aClassDefinition)
			   undoRenamings: renamingsInSession;
			   yourself)
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> classNameOf: aChange [
	"The name of the class that aChange is about, on either side. An earlier session that started from the same save may have renamed the class since."

	^ renamedClasses lastNameOf: (MCPImageLookup baseNameOf: aChange behaviorAffectedName)
]

{ #category : 'accessing' }
MCPLostChangeQuery >> directory [

	^ currentFile parent
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> displaceRemovalOf: aClassName [
	"Another class takes the name of one that the lost sessions removed. That one goes on under a name of its own, so that what a later session made of it is not taken for changes to the other. The changes made to its methods and comment before are moot."

	| newName removal removedClass |
	removal := classChanges at: aClassName ifAbsent: [ ^ self ].
	removal isRemoval ifFalse: [ ^ self ].
	classChanges removeKey: aClassName.
	commentChanges removeKey: aClassName ifAbsent: [ ].
	methodChanges associations
		select: [ :each | each value isOfClassNamed: aClassName ]
		thenDo: [ :each | methodChanges removeKey: each key ].
	removal isAddition ifTrue: [ ^ self ].
	removedClass := (renamedClasses named: aClassName) ifNil: [ renamedClasses addSavedAs: aClassName ].
	newName := renamedClasses freshNameFrom: removedClass nameSetAside besides: classChanges keys.
	removedClass beRemovedAs: newName.
	classChanges at: newName put: (self rename: removal to: newName)
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> elementNameOf: anEvent ifPresent: aBlock [
	"Evaluate aBlock with the element anEvent changed, named as a lost change names it: Foo>>bar or Foo class>>bar for a method, Foo for a class's definition, on either side, or comment. A protocol is not an element, nor is anything other than code. A class whose definition stays the same is not changed."

	anEvent isCodeChange ifFalse: [ ^ self ].
	anEvent isEpMethodChange ifTrue: [
			^ aBlock value:
				  (MCPLostMethodChange elementForBehaviorNamed: anEvent behaviorAffectedName selector: anEvent methodAffectedSelector) ].
	(anEvent isEpBehaviorChange and: [ anEvent isEpProtocolChange not and: [ anEvent mcpKeepsDefinition not ] ]) ifTrue: [
		aBlock value: (MCPImageLookup baseNameOf: anEvent behaviorAffectedName) ]
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> entriesOf: aStore after: aCount do: aBlock [
	"A whole file reads in one pass. Past a save point, the positions Ombu indexes skip what was saved without parsing it, which matters in the saved session's file: the longest, as it often loaded the code the image was built with."

	aCount = 0 ifTrue: [ ^ aStore entriesDo: aBlock ].
	aStore refresh.
	aCount + 1 to: aStore entriesCount do: [ :index |
	aStore entryFor: (aStore referenceToLocalName: index asString) ifPresent: aBlock ifAbsent: [ ] ]
]

{ #category : 'initialization' }
MCPLostChangeQuery >> initialize [

	super initialize.
	methodChanges := Dictionary new.
	classChanges := Dictionary new.
	commentChanges := Dictionary new.
	renamedClasses := MCPLostRenamedClasses new.
	renamingsInSession := OrderedCollection new.
	changedInSessionInProgress := Set new.
	loadsInProgress := Set new.
	position := 0.
	files := OrderedCollection new.
	warnings := OrderedCollection new
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> isLoad: anEntry orMadeByOneOf: someLoadReferences [
	"A load logs itself first, then each change it makes with the load as its trigger, so the loads read so far in the file, someLoadReferences, tell its changes apart."

	anEntry content isMonticelloVersionsLoad ifTrue: [
			someLoadReferences add: (anEntry tags at: OmStore selfReferenceKey).
			^ true ].
	^ someLoadReferences includes: (anEntry tags at: EpLog triggererReferenceKey ifAbsent: [ nil ])
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> isSettingAside: aClassName as: anotherClassName [
	"Whether the session being read only gave a class that an earlier one had removed the name it goes by since. A restore does so before another class takes the name of that one, and may have stopped before it removed it."

	^ aClassName = anotherClassName and: [
			  (renamedClasses named: aClassName)
				  ifNil: [ false ]
				  ifNotNil: [ :renamedClass | renamedClass isSetAside and: [ (classChanges at: aClassName) isRemoval ] ] ]
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> lastNamesIn: aClassDefinition [
	"aClassDefinition, naming the classes by the last names the lost sessions gave them. It is changed in place, and with it what its change answers to behaviorNameOf:, so that is asked first."

	renamedClasses hasNamesOfEarlierSessions ifTrue: [
		MCPLostClassChange giveNamesTo: aClassDefinition from: [ :name | renamedClasses lastNameOf: name ] ].
	^ aClassDefinition
]

{ #category : 'accessing' }
MCPLostChangeQuery >> lostChanges [
	"The changes the image does not hold, compared with it at each call."

	^ self changes reject: [ :each | each isInImage ]
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> noteAdditionInSessionInProgressTo: aClassName [
	"The class is new, or Pharo 13 only built it again. One that was there at the save can be made anew only once the session in progress removed or renamed it, and that change counted already. So the class is not new when the image still has one of that name that a lost session renamed."

	(renamedClasses waitingFor: aClassName) ifNotNil: [ ^ self ].
	classChanges
		at: aClassName
		ifPresent: [ :change | change isAddition ifTrue: [ self noteChangeInSessionInProgressTo: aClassName ] ]
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> noteChangeInSessionInProgressTo: anElementName [
	"The session in progress changed the element: a lost change to it is no longer the image's latest word on it. A class that the lost sessions renamed still has its name at the save there."

	changedInSessionInProgress add: anElementName.
	{
		methodChanges.
		classChanges.
		commentChanges } do: [ :each |
			each
				at: anElementName
				ifPresent: [ :change | change isOfAClassNamedOtherwiseInImage ifFalse: [ change beChangedInSessionInProgress ] ] ].
	(renamedClasses waitingFor: anElementName) ifNotNil: [ :renamedClass |
		classChanges select: [ :each | each isOf: renamedClass ] thenDo: [ :each | each beChangedInSessionInProgress ] ]
]

{ #category : 'updating' }
MCPLostChangeQuery >> noteEntryOfSessionInProgress: anEntry [
	"What a load of the session in progress changed is no work of its own, which restoring would discard: loading again what an earlier session had loaded is how its lost changes find their classes. Nor is a renaming that the lost sessions had made, which leaves nothing to discard."

	(self isLoad: anEntry orMadeByOneOf: loadsInProgress) ifTrue: [ ^ self ].
	self noteNameTakenBy: anEntry content.
	self elementNameOf: anEntry content ifPresent: [ :name |
			anEntry content mcpAddsClass ifTrue: [ ^ self noteAdditionInSessionInProgressTo: name ].
			(anEntry content mcpRestoresNameAmong: renamedClasses)
				ifTrue: [ changedInSessionInProgress add: name ]
				ifFalse: [ self noteChangeInSessionInProgressTo: name ] ]
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> noteNameTakenBy: anEvent [
	"The session in progress may give a class of its own the name that a renamed one had at the save."

	anEvent isCodeChange ifTrue: [ renamedClasses noteNameTakenBy: anEvent ]
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> ofItsClass: aLostChange [
	"aLostChange, told which class of the image it is about."

	^ aLostChange
		  renamedClasses: renamedClasses;
		  renamedClass: (renamedClasses named: aLostChange affectedClassName);
		  yourself
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> packageNameOf: aChange [
	"Epicea names the package of a method change, and gives that of a class change by its name or, from Pharo 12 on, as a package definition."

	^ aChange affectedPackageName ifNotNil: [ :package |
			  package isString
				  ifTrue: [ package asString ]
				  ifFalse: [ package name asString ] ]
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> readChanges [

	self readSavedSession.
	self sessionsSinceSave do: [ :each | self readEntriesOf: each after: 0 ].
	^ (methodChanges values , classChanges values , commentChanges values reject: [ :each | each isSuperseded ]) sort: [ :first :second |
		  first position < second position ]
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> readChangesOf: aFile after: aCount into: changesByPosition [
	"Add the code changes, each under the position of its entry. Those that a load made are left out: the files it loaded hold them, and a Pharo that does not log loads would never list them. So are the additions of classes that Pharo only built again: what was made of those classes before stands."

	| builtAgain classesBuiltAgain loads |
	loads := Set new.
	builtAgain := IdentitySet new.
	classesBuiltAgain := MCPClassesBuiltAgain new
		                     savedNameBlock: [ :name | renamedClasses hadAtSave: name ];
		                     yourself.
	[
		self entriesOf: (EpLog fromFile: aFile) store after: aCount do: [ :entry |
				files addIfNotPresent: aFile.
				position := position + 1.
				((self isLoad: entry orMadeByOneOf: loads) or: [ entry content isCodeChange not ]) ifFalse: [
						builtAgain addAll: (classesBuiltAgain additionsBuiltAgainFor: entry content).
						changesByPosition add: position -> entry content ] ] ] ensure: [
		changesByPosition removeAllSuchThat: [ :each | builtAgain includes: each value ] ]
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> readEntriesOf: aFile after: aCount [
	"Visit the changes in the entries of aFile past its first aCount, oldest first. A file a crash cut short, or one naming a class this image lacks, is read up to the entry that cannot be, and a warning says so."

	| changesByPosition last start |
	start := position.
	changesByPosition := OrderedCollection new.
	renamedClasses startSession.
	renamingsInSession removeAll.
	self warningWithCountFrom: start - aCount of: aFile do: [ self readChangesOf: aFile after: aCount into: changesByPosition ].
	last := position.
	self warningWithCountFrom: start - aCount of: aFile do: [
			changesByPosition do: [ :each |
					position := each key.
					each value accept: self ] ].
	position := last
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> readSavedSession [
	"The session that was saved went on writing its own file after the save, and what it wrote then is lost too."

	| file |
	self savePoint isNull ifTrue: [ ^ self ].
	file := OmFileStore fileReferenceForStoreNamed: self savePoint globalName inDirectory: self directory.
	(file exists and: [ file ~= currentFile ]) ifTrue: [ self readEntriesOf: file after: self savePoint localName asInteger ]
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> recordAddition: aChange of: aClassDefinition [
	"A lost session can only add a class whose name is free. When one removed the class that had the name, that is another class."

	| name |
	name := self behaviorNameOf: aChange.
	self displaceRemovalOf: name.
	self
		recordDefinitionOf: name
		from: nil
		to: (self lastNamesIn: aClassDefinition)
		by: aChange
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> recordDefinitionOf: aClassName from: aClassDefinition to: anotherClassDefinition by: aChange [
	"aClassDefinition is the class before aChange, nil where it did not exist, anotherClassDefinition after it, by the last names of the classes. Only the first change to the class says what it was at the save."

	(classChanges at: aClassName ifAbsentPut: [ self classChangeNamed: aClassName saved: aClassDefinition ])
		becomes: anotherClassDefinition at: position;
		packageName: (self packageNameOf: aChange)
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> recordMethodChange: aChange from: aMethodDefinition to: anotherMethodDefinition [
	"aMethodDefinition is the method before aChange, anotherMethodDefinition after it, nil where it does not exist. Only the first change to the method says what it was at the save."

	| behaviorName |
	behaviorName := self behaviorNameOf: aChange.
	(methodChanges
		 at: (MCPLostMethodChange elementForBehaviorNamed: behaviorName selector: aChange methodAffectedSelector)
		 ifAbsentPut: [
				 self ofItsClass:
						 (MCPLostMethodChange behaviorName: behaviorName selector: aChange methodAffectedSelector saved: aMethodDefinition) ])
		becomes: anotherMethodDefinition at: position;
		packageName: (self packageNameOf: aChange)
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> recordModification: aChange from: aClassDefinition to: anotherClassDefinition [
	"Pharo also logs as modified a class it only built again, when the text of its class side changed with a trait of its superclass: what was made of that class before stands."

	aChange mcpKeepsDefinition ifTrue: [ ^ self ].
	MCPLostClassChange keepPackageOf: aClassDefinition in: anotherClassDefinition.
	self
		recordDefinitionOf: (self classNameOf: aChange)
		from: aClassDefinition
		to: (self lastNamesIn: anotherClassDefinition)
		by: aChange
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> recordRemoval: aChange of: aClassDefinition [
	"A class removed takes its methods and comment with it, so the changes made to them before are moot. Epicea records a removed class once Pharo has renamed it obsolete, and patches its definition back, which before Pharo 12 does not read as the class did: when the removal is the first change read, the definition at the save is not known."

	| name |
	name := self classNameOf: aChange.
	(classChanges at: name ifAbsentPut: [
				 (self classChangeNamed: name saved: aClassDefinition)
					 savedStateIsUnknown;
					 yourself ])
		becomes: nil at: position;
		packageName: (self packageNameOf: aChange).
	self supersedeMembersOf: name.
	renamedClasses endInSession: aChange behaviorAffectedName asString
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> recordRepackaging: aChange [
	"A move records the whole definition after it, so restoring it restores what earlier changes to the definition made too. It does not record the definition before it."

	| name |
	name := self behaviorNameOf: aChange.
	(classChanges at: name ifAbsentPut: [
				 (self classChangeNamed: name saved: nil)
					 savedStateIsUnknown;
					 yourself ])
		becomes: (self lastNamesIn: aChange behaviorAffected) at: position;
		packageName: (self packageNameOf: aChange)
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> rename: aLostChange to: aClassName [
	"aLostChange, now about the class of that name."

	^ aLostChange
		  renameClassTo: aClassName;
		  renamedClass: (renamedClasses named: aClassName);
		  yourself
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> renameMembersOf: aClassName to: anotherClassName [

	(commentChanges removeKey: aClassName ifAbsent: [ nil ]) ifNotNil: [ :comment |
		commentChanges at: anotherClassName put: (self rename: comment to: anotherClassName) ].
	methodChanges associations select: [ :each | each value isOfClassNamed: aClassName ] thenDo: [ :each |
			| change |
			methodChanges removeKey: each key.
			change := self rename: each value to: anotherClassName.
			methodChanges at: change element put: change ]
]

{ #category : 'accessing' }
MCPLostChangeQuery >> savePoint [

	^ savePoint
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> savePointOf: anEpLog notingChangesIn: someElementNames additionsIn: someClassNames [
	"The entry the session in progress follows: the last save it logged, when it saved the image without quitting, or else the prior of its first entry, or, while it has logged none, the head the session store kept from the save. Its file is read once, from the start, adding to someElementNames each element its changes name, or to someClassNames each class it logs as added, but for those a load made. An entry that cannot be read, as one still being written, ends the reading, and a warning says so."

	| count first save |
	count := 0.
	first := nil.
	save := nil.
	[
		(EpLog fromFile: currentFile) store entriesDo: [ :entry |
				count := count + 1.
				count = 1 ifTrue: [ first := entry ].
				entry content mcpIsImageSave ifTrue: [ save := entry tags at: OmStore selfReferenceKey ].
				(self isLoad: entry orMadeByOneOf: loadsInProgress) ifFalse: [
						self noteNameTakenBy: entry content.
						self addElementOf: entry content toChanged: someElementNames orAdded: someClassNames ] ] ]
		on: Error
		do: [ :error | warnings add: (self warningForFile: currentFile readUpTo: count error: error) ].
	save ifNotNil: [ ^ save ].
	first ifNil: [ ^ anEpLog headReference ].
	^ anEpLog priorReferenceAt: first
]

{ #category : 'accessing' }
MCPLostChangeQuery >> sessionNames [
	"The files of the sessions the changes come from, oldest first."

	self changes.
	^ files collect: [ :each | each basename ] as: Array
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> sessionsSinceSave [
	"The other sessions started from the same save, each in a file of its own whose first entry follows the save point, in the order they were written."

	self directory exists ifFalse: [ ^ #(  ) ].
	^ (self directory files select: [ :each |
		   each extension = 'ombu' and: [ each ~= currentFile and: [ self startsAtSavePoint: each ] ] ]) sort: [ :first :second |
		  self wasWritten: first before: second ]
]

{ #category : 'initialization' }
MCPLostChangeQuery >> setLog: anEpLog file: aFileReference [
	"The session in progress is read first, for the save point and for the elements it changed, then the sessions since the save, whose changes to those elements the image went on without."

	| addedInSession changedInSession |
	currentFile := aFileReference.
	addedInSession := Set new.
	changedInSession := Set new.
	savePoint := self savePointOf: anEpLog notingChangesIn: changedInSession additionsIn: addedInSession.
	self changes.
	renamedClasses findClasses.
	addedInSession do: [ :each | self noteAdditionInSessionInProgressTo: each ].
	changedInSession do: [ :each | self noteChangeInSessionInProgressTo: each ]
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> startsAtSavePoint: aFile [
	"Only the first entry is read: a file of another branch of the history is left without reading the rest."

	| first |
	first := (EpLog fromFile: aFile) firstEntryIfAbsent: [ ^ false ].
	^ (first tags at: EpLog priorReferenceKey ifAbsent: [ ^ false ]) = self savePoint
]

{ #category : 'private - recording' }
MCPLostChangeQuery >> supersedeMembersOf: aClassName [

	methodChanges select: [ :each | each isOfClassNamed: aClassName ] thenDo: [ :each | each supersede ].
	commentChanges at: aClassName ifPresent: [ :each | each supersede ]
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitBehaviorCategoryChange: aChange [
	"Before Pharo 12, a class moved to another category. Epicea's visitor trait has this selector only then, and it is defined here rather than in a package loaded only then: overriding a trait's method from another package moves it between the packages, and Pharo 10 and 11 then mark both modified, and MCP too, whose name begins MCP-IDE's."

	self recordRepackaging: aChange
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitBehaviorCommentChange: aChange [

	| name |
	name := self behaviorNameOf: aChange.
	(commentChanges at: name ifAbsentPut: [ self ofItsClass: (MCPLostCommentChange className: name saved: aChange oldComment) ])
		becomes: aChange newComment stamped: aChange newStamp at: position;
		packageName: (self packageNameOf: aChange)
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitBehaviorNameChange: aChange [
	"The class goes on under its new name with the changes made to it before, and the image may still have it under the old one. The definitions recorded so far that name it follow: Epicea logs nothing for its subclasses. The old name is the one an earlier session gave the class, when one did."

	| change newName oldName renamedClass |
	oldName := renamedClasses lastNameOf: aChange oldName asString.
	newName := aChange newName asString.
	renamingsInSession add: aChange oldName asString -> newName.
	(self isSettingAside: oldName as: newName) ifTrue: [ ^ (renamedClasses named: newName) keepNameInSession: newName ].

	change := classChanges removeKey: oldName ifAbsent: [
			          (self classChangeNamed: oldName saved: nil)
				          savedStateIsUnknown;
				          yourself ].
	self displaceRemovalOf: newName.
	renamedClass := renamedClasses named: oldName.
	(renamedClass isNil and: [ change isAddition not ]) ifTrue: [ renamedClass := renamedClasses addSavedAs: oldName ].
	renamedClass ifNotNil: [ renamedClass newName: newName ].
	change
		becomes: (self lastNamesIn: aChange behaviorAffected) at: position;
		packageName: (self packageNameOf: aChange).
	classChanges at: newName put: (self rename: change to: newName).
	self renameMembersOf: oldName to: newName.

	classChanges do: [ :each | each referToClassNamed: newName insteadOf: oldName ]
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitBehaviorRepackagedChange: aChange [
	"From Pharo 12 on, a class moved to another package or tag."

	self recordRepackaging: aChange
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitClassAddition: aChange [

	self recordAddition: aChange of: aChange classAdded
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitClassModification: aChange [

	self recordModification: aChange from: aChange oldClass to: aChange newClass
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitClassRemoval: aChange [

	self recordRemoval: aChange of: aChange classRemoved
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitCodeChange: aChange [
	"Any other code change touches no element the tools restore: a protocol comes with each method, a package with each definition."

	
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitMethodAddition: aChange [

	self recordMethodChange: aChange from: nil to: aChange methodAdded
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitMethodModification: aChange [

	self recordMethodChange: aChange from: aChange oldMethod to: aChange newMethod
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitMethodRemoval: aChange [

	self recordMethodChange: aChange from: aChange methodRemoved to: nil
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitTraitAddition: aChange [

	self recordAddition: aChange of: aChange traitAdded
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitTraitModification: aChange [
	"A change to the class side is logged with the definition of that side, which holds the one of the trait."

	self recordModification: aChange from: aChange oldTrait instanceSide to: aChange newTrait instanceSide
]

{ #category : 'visitor' }
MCPLostChangeQuery >> visitTraitRemoval: aChange [

	self recordRemoval: aChange of: aChange traitRemoved
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> warningForFile: aFile readUpTo: aCount error: anError [

	^ String streamContents: [ :stream |
			  stream << aFile basename << ' could not be read past its entry ' << aCount printString
			  << ', so the changes it records after it are not listed: ' << anError mcpMessageText ]
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> warningWithCountFrom: aPosition of: aFile do: aBlock [
	"An error in aBlock ends it, and a warning says up to which entry aFile was read, the first one being just after aPosition."

	aBlock
		on: Error
		do: [ :error | warnings add: (self warningForFile: aFile readUpTo: position - aPosition error: error) ]
]

{ #category : 'accessing' }
MCPLostChangeQuery >> warnings [
	"What could not be read."

	self changes.
	^ warnings asArray
]

{ #category : 'private - reading' }
MCPLostChangeQuery >> wasWritten: aFile before: anotherFile [
	"Sessions started from one save run one after the other, so their last writes order them; the name breaks a tie a coarse clock leaves."

	| otherTime time |
	time := aFile modificationTime.
	otherTime := anotherFile modificationTime.
	time = otherTime ifTrue: [ ^ aFile basename <= anotherFile basename ].
	^ time < otherTime
]
