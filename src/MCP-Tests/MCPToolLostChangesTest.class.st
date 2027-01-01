"
Tests for history_lost_change_list and history_lost_change_restore, and for the notice other answers end with when the image lost changes to the packages or classes they are about, which names history_lost_change_list.

Each test runs with a change history of its own, in a memory directory: the session in progress starts from a save point, and a lost session is a log file of its own whose first entry follows the same save point, written while a monitor on it records what the test changes. The test then takes those changes back out of the image without logging them, as a crash or a stop without saving leaves the image.
"
Class {
	#name : 'MCPToolLostChangesTest',
	#superclass : 'MCPChangeHistoryTestCase',
	#instVars : [
		'savePoint'
	],
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'private - classes' }
MCPToolLostChangesTest >> addClassSlot: aSlotName toClassNamed: aClassName [

	self callToolNamed: 'class_update' withArguments: {
			(#name -> aClassName).
			(#classSlots -> { (#add -> { aSlotName }) } asDictionary) } asDictionary
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> addSlot: aSlotName toClassNamed: aClassName [

	self callToolNamed: 'class_update' withArguments: {
			(#name -> aClassName).
			(#slots -> { (#add -> { aSlotName }) } asDictionary) } asDictionary
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> addedClassName [
	"A class a lost session added."

	^ 'MCPToolLostChangesTempAdded'
]

{ #category : 'private - asserting' }
MCPToolLostChangesTest >> assertNothingIsLost [

	self
		assert: (self summaryFrom: self list)
		equals: 'Nothing is lost: the image holds every change of the 1 session since it was last saved.'
]

{ #category : 'private - asserting' }
MCPToolLostChangesTest >> assertNoticeAboutSavedClass [

	self assert:
		((self summaryOf: 'class_get' with: { (#name -> self savedClassName) }) endsWith:
			 (self noticeOfOneChangeTo: self savedClassName))
]

{ #category : 'private - asserting' }
MCPToolLostChangesTest >> assertRestoresANewClassBuiltAgainOnceWithComment: aString [

	| changes data |
	self loseANewClassBuiltAgainOnceWithComment: aString.

	changes := ((self dataFrom: self list) at: #changes) collect: [ :each | each at: #element ].
	data := self dataFrom: (self restore: #(  )).

	self assertCollection: changes asSet hasSameElements: {
			self savedTraitName.
			self addedClassName }.
	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self addedClassName) superclass identicalTo: (self classNamed: self savedClassName).
	aString ifNotNil: [ self assert: (self classNamed: self addedClassName) comment equals: aString ].
	self assertNothingIsLost
]

{ #category : 'private - asserting' }
MCPToolLostChangesTest >> assertRestoresOnlyWhenForcedTheSlotsOf: aClass [
	"The lost session gave aClass two slots, and a load of the session in progress left it with one."

	| changes result |
	changes := (self dataFrom: self list) at: #changes.
	self assert: (changes collect: [ :each | each at: #element ]) equals: { aClass name asString }.
	self assert: (changes first at: #conflict) equals: 'The image changed it since it was saved: restoring discards that change.'.

	result := self restore: #(  ).
	self assert: ((self errorFrom: result) at: #errorCode) equals: 'LostChangesNotRestored'.
	self assert: aClass slotNames equals: #( rescued ).

	result := self restore: { (#force -> true) }.
	self assert: (self summaryFrom: result) equals: 'Restored 1 lost change.'.
	self assert: aClass slotNames equals: #( rescued more ).
	self assertNothingIsLost
]

{ #category : 'private - asserting' }
MCPToolLostChangesTest >> assertTheOtherHasTheNameOfTheRemovedClassAfter: aBlock [
	"aBlock is what a second lost session did, once a first one had the other saved class take the name of the first one, which it removed."

	| data other |
	self savedClass.
	self otherSavedClass.
	self inSessionNamed: 'first' do: [ self removeSavedClassAndGiveItsNameToTheOther ].
	self removeFixtureClasses.
	self savedClass.
	self otherSavedClass.
	self inSessionNamed: 'second' do: aBlock.
	self removeFixtureClasses.
	self removeClassNamed: self savedClassName , 'Renamed'.
	self savedClass.
	other := self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self savedClassName) identicalTo: other.
	self assertCollection: other localSelectors hasSameElements: #( value other taken ).
	self deny: (self class environment includesKey: self otherSavedClassName asSymbol).
	self deny: (self class environment includesKey: (self savedClassName , 'Renamed') asSymbol).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> createLoggedClassNamed: aClassName [
	"A class with a slot, as a lost session adds one."

	^ self createLoggedClassNamed: aClassName superclassName: 'Object' slots: #( rescued )
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> createLoggedClassNamed: aClassName superclassName: aSuperclassName slots: someSlotNames [
	"As createClassNamed:superclassName:slots:classSlots: does, but logged."

	self packageOrganizer ensurePackage: self generatedPackageName.
	^ (self classCreationNamed: aClassName superclassName: aSuperclassName)
		  slots: someSlotNames;
		  buildClass
]

{ #category : 'private - asserting' }
MCPToolLostChangesTest >> denyNoticeAboutSavedClass [

	self summariesAboutSavedClass do: [ :each | self deny: (each includesSubstring: 'history_lost_change_list') description: each ]
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> fixtureClassNames [
	"They are removed from the last one on: the trait once no class uses it."

	^ {
		  self savedTraitName.
		  self savedClassName.
		  self otherSavedClassName.
		  self addedClassName.
		  self renamedClassName.
		  self subclassName }
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> inSessionLoggedTo: aLog do: aBlock [

	| session |
	session := EpMonitor current.
	self logTo: aLog.
	[ aBlock value ] ensure: [
			EpMonitor current disable.
			aLog store flush.
			EpMonitor current: session.
			session enable ]
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> inSessionNamed: aName do: aBlock [
	"Run aBlock in a session started from the same save as the session in progress, logged to a file of its own."

	^ self inSessionNamed: aName startingAt: savePoint do: aBlock
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> inSessionNamed: aName startingAt: aReference do: aBlock [

	^ self inSessionLoggedTo: (self logNamed: aName startingAt: aReference) do: aBlock
]

{ #category : 'private - calling' }
MCPToolLostChangesTest >> list [

	^ self callToolNamed: 'history_lost_change_list' withArguments: Dictionary new
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> loadClassNamed: aClassName [
	"Have the session in progress load a version of the class with one slot."

	| class |
	class := self
		         createClassNamed: aClassName
		         superclassName: 'Object'
		         slots: #( rescued )
		         classSlots: #(  ).
	self logLoadMaking: (EpClassAddition class: class asEpiceaRingDefinition) in: EpMonitor current log.
	^ class
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> logInNoPackage: aClass from: aClassDefinition [
	"Log that aClass, which was as aClassDefinition, changed to what it is now, as Pharo 13 does while the class it builds has no package yet: its definition, which ends with the tag and the package, names no tag."

	| definition source start |
	definition := aClass asEpiceaRingDefinition.
	source := definition definitionSource.
	start := source findString: 'tag: '''.
	start = 0 ifTrue: [ start := source findString: 'package: ''' ].
	definition
		definitionSource: (source first: start - 1) , 'package: ''_UnpackagedPackage''';
		package: (RGPackageDefinition named: #_UnpackagedPackage).
	EpMonitor current addEvent: (EpClassModification oldClass: aClassDefinition newClass: definition)
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> logLoadMaking: aChange in: aLog [
	"Log a load, then aChange with that load as its trigger, as a Pharo that logs loads does."

	| load loadClass |
	"Sent by name: the class is not in every Pharo."
	loadClass := self class environment at: #EpMonticelloVersionsLoad.
	load := aLog addEntryWith: (loadClass perform: #versionNames: with: #( 'MCP-Tests-Generated-1' )) tags: [ :tags |  ].
	aLog addEntryWith: aChange tags: [ :tags | tags at: EpLog triggererReferenceKey put: (aLog referenceTo: load) ]
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> logNamed: aName startingAt: aReference [
	"A session's log, whose first entry follows aReference: the save the session started from."

	| log |
	log := EpLog newWithStore: (OmBlockFileStore named: aName inDirectory: logDirectory).
	log addEntryWith: EpSessionStart new tags: [ :tags | tags at: EpLog priorReferenceKey put: aReference ].
	^ log
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> loseAMethod [
	"The saved class, to which a session stopped without saving added a method the image lacks."

	| class |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'rescuedValue ^ 42' classified: 'accessing' ].
	self removeSelector: #rescuedValue from: class.
	^ class
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> loseANewClassBuiltAgainOnceWithComment: aString [
	"A lost session made a class below another one, both of a trait that it changed after that. Pharo 13 may log the class as added again once only, though two ways lead from it to the trait."

	self savedClassWithTraitOfAClassSlot.
	self inSessionNamed: 'lost' do: [
			| class trait definition |
			class := (self classCreationNamed: self addedClassName superclassName: self savedClassName)
				         traits: { self savedTraitName };
				         buildClass.
			aString ifNotNil: [ class comment: aString ].
			trait := self classNamed: self savedTraitName.
			definition := trait asEpiceaRingDefinition.
			self withoutEpiceaDuring: [ trait classSide addInstVarNamed: 'own' ].
			EpMonitor current
				addEvent: (EpClassAddition class: class asEpiceaRingDefinition);
				addEvent: (EpClassAddition class: class superclass asEpiceaRingDefinition);
				addEvent: (EpTraitAddition trait: trait asEpiceaRingDefinition);
				addEvent: (EpTraitModification oldTrait: definition newTrait: trait asEpiceaRingDefinition) ].
	self removeFixtureClasses.
	self savedClassWithTraitOfAClassSlot
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> methodDefinitionOf: aSelector returning: anInteger [
	"A method of the saved class as Epicea records it, without compiling it."

	^ (RGMethodDefinition className: self savedClassName selector: aSelector isMetaSide: false)
		  sourceCode: (String streamContents: [ :stream | stream << aSelector << ' ^ ' << anInteger printString ]);
		  protocol: #accessing;
		  yourself
]

{ #category : 'private - asserting' }
MCPToolLostChangesTest >> noticeOfOneChangeTo: aName [
	"The sentence an answer ends with when the image lost one change to aName, after the space that separates it."

	^ String streamContents: [ :stream |
		  stream << ' Since its last save, the image lost 1 change to ' << aName << ': history_lost_change_list lists it.' ]
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> otherSavedClass [
	"Another class the image had at its save, with a comment and a method of its own, created without logging it."

	| class |
	class := self savedClassNamed: self otherSavedClassName.
	self withoutEpiceaDuring: [
			class compile: 'other ^ 0' classified: 'accessing'.
			class comment: 'Other.' ].
	^ class
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> otherSavedClassName [
	"Another class the image had when it was saved."

	^ 'MCPToolLostChangesTempOther'
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> removeSavedClassAndGiveItsNameToTheOther [
	"What a lost session does: the other saved class takes the name of the first one, which is gone, and gets a method."

	| other |
	(self classNamed: self savedClassName) removeFromSystem.
	other := self classNamed: self otherSavedClassName.
	other rename: self savedClassName.
	other compile: 'taken ^ 1' classified: 'accessing'
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> renamedClassName [
	"The name a lost session gave a class."

	^ 'MCPToolLostChangesTempRenamed'
]

{ #category : 'private - calling' }
MCPToolLostChangesTest >> restore: someArguments [

	^ self callToolNamed: 'history_lost_change_restore' withArguments: someArguments asDictionary
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedClass [
	"The class the image had at its save, with one method, created without logging it."

	^ self savedClassNamed: self savedClassName
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedClassName [
	"A class the image had when it was saved."

	^ 'MCPToolLostChangesTempSaved'
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedClassNamed: aClassName [

	| class |
	class := self
		         createClassNamed: aClassName
		         superclassName: 'Object'
		         slots: #(  )
		         classSlots: #(  ).
	self withoutEpiceaDuring: [ class compile: 'value ^ 0' classified: 'accessing' ].
	^ class
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedClassWithTrait [
	"Another class the image had at its save, which uses a trait. The slot of the trait has Pharo build the subclasses of the class again as well."

	self savedTraitWithSlots: #( shared ).
	^ self createClassNamed: self otherSavedClassName superclassName: 'Object' traits: { self savedTraitName }
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedClassWithTraitOfAClassSlot [
	"A class the image had at its save, which uses a trait with a slot on its class side."

	self savedTraitWithClassSlot.
	^ self createClassNamed: self savedClassName superclassName: 'Object' traits: { self savedTraitName }
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedClassesBuiltTwice [
	"Two classes the image had at its save, which use a trait with a class-side slot and have a subclass each, so that Pharo 13 builds them twice to change them."

	self savedTraitWithClassSlot.
	{
		(self savedClassName -> self subclassName).
		(self otherSavedClassName -> self addedClassName) } do: [ :each |
			self createClassNamed: each key superclassName: 'Object' traits: { self savedTraitName }.
			self
				createClassNamed: each value
				superclassName: each key
				slots: #(  )
				classSlots: #(  ) ]
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedSubclass [
	"A subclass the saved class had at the save, with a method of its own, created without logging it."

	| class |
	class := self
		         createClassNamed: self subclassName
		         superclassName: self savedClassName
		         slots: #(  )
		         classSlots: #(  ).
	self withoutEpiceaDuring: [ class compile: 'other ^ 0' classified: 'accessing' ].
	^ class
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedSubclassWithTraitTwice [
	"A class the image had at its save, below one that uses a trait and whose superclass uses it as well."

	self savedTraitWithSlots: #(  ).
	self createClassNamed: self savedClassName superclassName: 'Object' traits: { self savedTraitName }.
	self createClassNamed: self otherSavedClassName superclassName: self savedClassName traits: { self savedTraitName }.
	^ self
		  createClassNamed: self subclassName
		  superclassName: self otherSavedClassName
		  slots: #(  )
		  classSlots: #(  )
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedTraitName [
	"A trait the image had when it was saved."

	^ 'MCPToolLostChangesTempTrait'
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedTraitWithClassSlot [
	"A trait the image had at its save, with a slot on its class side."

	| trait |
	trait := self savedTraitWithSlots: #(  ).
	self withoutEpiceaDuring: [ trait classSide addInstVarNamed: 'shared' ].
	^ trait
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> savedTraitWithSlots: someSlotNames [
	"A trait the image had at its save."

	^ self createTraitNamed: self savedTraitName slots: someSlotNames
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> setSuperclassOf: aClassName to: aSuperclassName [

	self callToolNamed: 'class_update' withArguments: {
			(#name -> aClassName).
			(#superclass -> aSuperclassName) } asDictionary
]

{ #category : 'running' }
MCPToolLostChangesTest >> setUp [

	super setUp.
	self logDirectoryIn: FileSystem memory.
	savePoint := OmReference globalName: 'saved' localName: '2'.
	self logTo: (self logNamed: 'current' startingAt: savePoint)
]

{ #category : 'private - history' }
MCPToolLostChangesTest >> skipUnlessLoadsAreLogged [
	"First in a test: a log that a test began would be written after tearDown deleted its directory."

	(self class environment includesKey: #EpMonticelloVersionsLoad) ifFalse: [ self skip: 'This Pharo does not log loads.' ]
]

{ #category : 'private - classes' }
MCPToolLostChangesTest >> subclassName [

	^ 'MCPToolLostChangesTempSub'
]

{ #category : 'private - calling' }
MCPToolLostChangesTest >> summariesAboutSavedClass [
	"What package_search, class_search, class_get and method_search answer about the saved class and its package."

	^ {
		  (self summaryOf: 'package_search' with: { (#query -> self generatedPackageName) }).
		  (self summaryOf: 'class_search' with: { (#query -> self savedClassName) }).
		  (self summaryOf: 'class_get' with: { (#name -> self savedClassName) }).
		  (self summaryOf: 'method_search' with: { (self searchScope: { (#packages -> { self generatedPackageName }) }) }) }
]

{ #category : 'private - calling' }
MCPToolLostChangesTest >> summaryOf: aToolName with: someArguments [

	^ self summaryFrom: (self callToolNamed: aToolName withArguments: someArguments asDictionary)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testACallLeavesItsChangesInTheHistoryFile [
	"An image that quits right after the answer keeps them there."

	self savedClass.
	self callToolNamed: 'method_compile' withArguments: {
			(#class -> self savedClassName).
			(#source -> 'rescued ^ 1') } asDictionary.
	self assert: ((logDirectory / 'current.ombu') contents includesSubstring: 'rescued')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testAClassBuiltAgainStaysInItsPackage [
	"Pharo 13 logs a class as in no package while it builds it again, here with what else the change made of it, then alone."

	| class data |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			| saved |
			saved := class asEpiceaRingDefinition.
			self withoutEpiceaDuring: [ class addInstVarNamed: 'own' ].
			self logInNoPackage: class from: saved.
			self logInNoPackage: class from: class asEpiceaRingDefinition ].
	self removeFixtureClasses.
	class := self savedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: class slotNames hasSameElements: #( own ).
	self assert: class package name asString equals: self generatedPackageName.
	self logInNoPackage: class from: class asEpiceaRingDefinition.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testAClassRemovedTakesItsMethodsWithIt [
	"Changing a method and then removing its class leaves one change: the class removed."

	| changes class |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			class compile: 'value ^ 1' classified: 'accessing'.
			class removeFromSystem ].
	class := self savedClass.
	changes := (self dataFrom: self list) at: #changes.
	self assert: (changes collect: [ :each | each at: #element ]) equals: { self savedClassName }.
	self assert: (changes first at: #change) equals: 'class removed'.
	self restore: #(  ).
	self deny: (self class environment includesKey: self savedClassName asSymbol)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testAFileCutShortIsReadUpToWhereItBreaks [
	"A crash can cut the last entry short. What comes before it is still listed, and a warning says the rest is not."

	| class result stream |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'value ^ 1' classified: 'accessing' ].
	self withoutEpiceaDuring: [ class compile: 'value ^ 0' classified: 'accessing' ].
	stream := ZnCharacterWriteStream on: (logDirectory / 'lost.ombu') binaryWriteStream encoding: #utf8.
	[
		stream setToEnd.
		stream nextPutAll: 'OmEntry { #tags : { #prior : OmRef' ] ensure: [ stream close ].
	result := self list.
	self assert: ((self dataFrom: result) at: #changes) size equals: 1.
	self assert: ((self warningsFrom: result) first beginsWith:
			 'lost.ombu could not be read past its entry 2, so the changes it records after it are not listed: ')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testAMethodWhoseClassIsMissingIsNotRestored [

	| result |
	self
		inSessionNamed: 'lost'
		do: [ (self createLoggedClassNamed: self addedClassName) compile: 'rescued ^ rescued' classified: 'accessing' ].
	self removeClassNamed: self addedClassName.
	result := self restore: { (#elements -> { (self addedClassName , '>>rescued') }) }.
	self assert: (self resultIndicatesError: result).
	self assert: (self summaryFrom: result) equals: (String streamContents: [ :stream |
				 stream << 'Restored no lost change.' << String lf << self addedClassName << '>>rescued: Its class ' << self addedClassName
				 << ' is not in the image.' ])
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testANameNoLostChangeHasIsNotRestored [

	| result |
	result := self restore: { (#elements -> #( 'Nowhere>>nothing' )) }.
	self assert: (self resultIndicatesError: result).
	self assert: (self summaryFrom: result) equals: (String streamContents: [ :stream |
			 stream << 'Restored no lost change.' << String lf << 'Nowhere>>nothing: No session since the image was last saved changed it.' ])
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testAReadingAnotherVersionMadeStopsNoChange [
	"Loading another version of MCP over the one that made the reading leaves the variables its query gained as nil. A change is logged all the same, and the next call reads again."

	| class reading |
	class := self savedClass.
	reading := MCPSessionLostChanges current.
	reading query instVarNamed: #loadsInProgress put: nil.

	class compile: 'value ^ 3'.

	self assert: (class >> #value) sourceCode equals: 'value ^ 3'.
	self deny: MCPSessionLostChanges current identicalTo: reading
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testClassGetSaysWhatTheClassLostOnEveryPage [

	self loseAMethod.
	#( 0 1 ) do: [ :offset |
			self assert: ((self summaryOf: 'class_get' with: {
						  (#name -> self savedClassName).
						  (#offset -> offset) }) endsWith: (self noticeOfOneChangeTo: self savedClassName)) ]
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testClassSearchSaysWhatThePackageOfItsClassesLost [
	"A class the lost session added is in no list: the package of the classes listed counts it."

	| class |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			self createLoggedClassNamed: self addedClassName.
			class compile: 'rescuedValue ^ 42' classified: 'accessing' ].
	self removeClassNamed: self addedClassName.
	self removeSelector: #rescuedValue from: class.
	self assert:
		((self summaryOf: 'class_search' with: { (#query -> self savedClassName) }) endsWith: (String streamContents: [ :stream |
					  stream << ' Since its last save, the image lost 2 changes to ' << self generatedPackageName
					  << ': history_lost_change_list lists them.' ]))
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testCountsWhatTheImageAlreadyHolds [
	"Loading the code again, or the session in progress, may have made a lost change already: it is not listed, but counted, so the answer still says the history was read."

	| class result |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'value ^ 1' classified: 'accessing' ].
	result := self list.
	self
		assert: (self summaryFrom: result)
		equals: 'Nothing is lost: the image holds every change of the 1 session since it was last saved.'.
	self assert: ((self dataFrom: result) at: #alreadyInImageCount) equals: 1
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testDoesNotListAClassThatTheSessionInProgressBuiltAgain [
	"With no change after it to explain it, the addition reads as if the session in progress had made the class. A lost session only built the class again, and the image has it as it was."

	| addition class |
	class := self savedClass.
	addition := EpClassAddition class: class asEpiceaRingDefinition.
	self inSessionNamed: 'lost' do: [ EpMonitor current addEvent: addition ].
	EpMonitor current addEvent: addition.

	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testDoesNotListASavedClassThatALoadBuiltAgainAsItWas [
	"A lost session only built the class again as well, and the image has it as it was."

	| class |
	self skipUnlessLoadsAreLogged.
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ EpMonitor current addEvent: (EpClassAddition class: class asEpiceaRingDefinition) ].
	self logLoadMaking: (EpClassAddition class: class asEpiceaRingDefinition) in: EpMonitor current log.

	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testDoesNotRenameAClassTheImageMadeSince [
	"The session in progress removed the class that a lost session had renamed, and made another one of its name."

	| class |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class rename: self renamedClassName ].
	self removeFixtureClasses.
	self savedClass removeFromSystem.
	class := self createLoggedClassNamed: self savedClassName.

	self restore: { (#force -> true) }.

	self assert: (self classNamed: self savedClassName) identicalTo: class.
	self deny: (self classNamed: self renamedClassName) identicalTo: class
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testKeepsAClassToRemoveWhileItHasSubclasses [
	"Its subclass was removed first. To remove the class alone would leave the subclass below an obsolete class."

	| class result subclass |
	self savedClass.
	self savedSubclass.
	self inSessionNamed: 'lost' do: [
			(self classNamed: self subclassName) removeFromSystem.
			(self classNamed: self savedClassName) removeFromSystem ].
	class := self savedClass.
	subclass := self savedSubclass.

	result := self restore: { (#elements -> self savedClassName) }.

	self assert: ((self summaryFrom: result) endsWith: (String streamContents: [ :stream |
				  stream << self savedClassName << ': The image has subclasses of it: ' << self subclassName << '.' ])).
	self assert: subclass superclass identicalTo: class.
	self assert: (self classNamed: self savedClassName) identicalTo: class
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testLeavesOutAClassOfALoadThatPharoBuiltAgain [
	"The files of the load hold the class, also when Pharo 13 builds it again later."

	| addition lostLog |
	self skipUnlessLoadsAreLogged.
	addition := EpClassAddition class: self savedClass asEpiceaRingDefinition.
	self removeFixtureClasses.
	lostLog := self logNamed: 'lost' startingAt: savePoint.
	self logLoadMaking: addition in: lostLog.
	lostLog addEntryWith: addition tags: [ :tags |  ].
	lostLog store flush.

	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testLeavesOutSessionsOfAnotherSave [

	| class result |
	class := self savedClass.
	self
		inSessionNamed: 'other'
		startingAt: (OmReference globalName: 'saved' localName: '1')
		do: [ class compile: 'otherValue ^ 1' classified: 'accessing' ].
	self removeSelector: #otherValue from: class.
	result := self list.
	self assert: (self summaryFrom: result) equals: 'No session ran since the image was last saved, so it lost nothing.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testLeavesOutWhatALoadChanged [
	"The files a load loaded hold what it changed, so that is not work lost. A Pharo that logs loads logs each change with the load as its trigger."

	| lostLog |
	self skipUnlessLoadsAreLogged.
	self savedClass.
	lostLog := self logNamed: 'lost' startingAt: savePoint.
	self logLoadMaking: (EpMethodAddition method: (self methodDefinitionOf: #loadedValue returning: 1)) in: lostLog.
	lostLog addEntryWith: (EpMethodAddition method: (self methodDefinitionOf: #rescuedValue returning: 2)) tags: [ :tags |  ].
	lostLog store flush.
	self
		assert: (((self dataFrom: self list) at: #changes) collect: [ :each | each at: #element ])
		equals: { (self savedClassName , '>>rescuedValue') }
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testListsAndRestoresALargeHistoryQuickly [
	"Previews over 2,530 history entries took 15 minutes. A lost session of 1,000 entries, 25 versions of 40 methods, is read once, into one change per method."

	| class listed lostLog restored selectors start |
	self timeLimit: 2 minutes.
	class := self savedClass.
	selectors := (1 to: 40) collect: [ :index |
		             (String streamContents: [ :stream | stream << 'value' << index printString ]) asSymbol ].
	self withoutEpiceaDuring: [
		selectors do: [ :each | class compile: (self methodDefinitionOf: each returning: 0) sourceCode classified: 'accessing' ] ].
	lostLog := self logNamed: 'lost' startingAt: savePoint.
	1 to: 25 do: [ :version |
			selectors do: [ :each |
					lostLog
						addEntryWith: (EpMethodModification
								 oldMethod: (self methodDefinitionOf: each returning: version - 1)
								 newMethod: (self methodDefinitionOf: each returning: version))
						tags: [ :tags |  ] ] ].
	lostLog store flush.
	start := Time millisecondClockValue.
	listed := self list.
	self assert: (Time millisecondsSince: start) < 10000.
	start := Time millisecondClockValue.
	restored := self restore: #(  ).
	self assert: (Time millisecondsSince: start) < 30000.
	self
		assert: (self summaryFrom: listed)
		equals: 'Listed 25 of 40 lost changes, from 1 session since the image was last saved. Next page: offset 25.'.
	self assert: (self summaryFrom: restored) equals: 'Restored 40 lost changes.'.
	self assert: (class >> #value40) sourceCode equals: 'value40 ^ 25'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testListsTheLastChangeToEachElementAcrossSessions [
	"Every session since the save starts from it, so the last session written has the last word."

	| change class data |
	class := self savedClass.
	self inSessionNamed: 'lost-1' do: [
			class compile: 'value ^ 1' classified: 'accessing'.
			class compile: 'value ^ 2' classified: 'accessing' ].
	self inSessionNamed: 'lost-2' do: [ class compile: 'value ^ 3' classified: 'accessing' ].
	self withoutEpiceaDuring: [ class compile: 'value ^ 0' classified: 'accessing' ].
	data := self dataFrom: self list.
	self assert: (data at: #sessions) equals: #( 'lost-1.ombu' 'lost-2.ombu' ).
	self assert: (data at: #changes) size equals: 1.
	change := (data at: #changes) first.
	self assert: (change at: #change) equals: 'method modified'.
	self assert: (change at: #source) equals: 'value ^ 3'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testListsWhatASessionStoppedWithoutSavingAdded [

	| change class data result |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'rescuedValue ^ 42' classified: 'rescuing' ].
	self removeSelector: #rescuedValue from: class.
	result := self list.
	data := self dataFrom: result.
	self assert: (self summaryFrom: result) equals: 'Listed 1 lost change, from 1 session since the image was last saved.'.
	self assert: (data at: #sessions) equals: #( 'lost.ombu' ).
	change := (data at: #changes) first.
	self assert: (change at: #element) equals: self savedClassName , '>>rescuedValue'.
	self assert: (change at: #change) equals: 'method added'.
	self assert: (change at: #protocol) equals: 'rescuing'.
	self assert: (change at: #source) equals: 'rescuedValue ^ 42'.
	self deny: (change includesKey: #conflict)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testLoadingItsClassForgetsTheReading [
	"The version being loaded may read otherwise than the one that made the reading, and a load logs no change on some Pharo versions."

	| reading |
	reading := MCPSessionLostChanges current.
	self assert: MCPSessionLostChanges current identicalTo: reading.

	MCPSessionLostChanges initialize.

	self deny: MCPSessionLostChanges current identicalTo: reading
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testMethodSearchScopedToPackagesOrClassesSaysWhatTheyLost [
	"Each package and class the scope names that lost the change is named, and the change counts once. A search its scope does not narrow is about no package or class."

	self loseAMethod.
	self assert:
		((self summaryOf: 'method_search' with: { (self searchScope: { (#packages -> { self generatedPackageName }) }) }) endsWith:
			 (self noticeOfOneChangeTo: self generatedPackageName)).
	self assert:
		((self summaryOf: 'method_search' with: { (self searchScope: { (#classes -> { (self savedClassName , ' class') }) }) })
			 endsWith: (self noticeOfOneChangeTo: self savedClassName)).
	self assert: ((self summaryOf: 'method_search' with: { (self searchScope: {
					   (#packages -> { self generatedPackageName }).
					   (#classes -> { self savedClassName }) }) }) endsWith: (self noticeOfOneChangeTo:
				  (String streamContents: [ :stream | stream << self generatedPackageName << ' and ' << self savedClassName ]))).
	self deny: ((self summaryOf: 'method_search' with: { (#query -> 'rescuedValue') }) includesSubstring: 'history_lost_change_list')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testNamesANewClassThatALoadBroughtAfterTheFirstList [

	self skipUnlessLoadsAreLogged.
	self
		inSessionNamed: 'lost'
		do: [ self createLoggedClassNamed: self addedClassName superclassName: 'Object' slots: #( rescued more ) ].
	self removeFixtureClasses.
	self list.

	self assertRestoresOnlyWhenForcedTheSlotsOf: (self loadClassNamed: self addedClassName)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testNamesANewClassThatALoadBroughtBeforeTheFirstList [
	"The image has a class of that name only since the load, so the lost session made its own."

	self skipUnlessLoadsAreLogged.
	self
		inSessionNamed: 'lost'
		do: [ self createLoggedClassNamed: self addedClassName superclassName: 'Object' slots: #( rescued more ) ].
	self removeFixtureClasses.

	self assertRestoresOnlyWhenForcedTheSlotsOf: (self loadClassNamed: self addedClassName)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testNamesASavedClassThatALoadBuiltAgain [
	"Pharo 13 logs the saved class as added in both sessions. Nothing tells it from a new class that a load brought, so the change to it is named, and restored only when forced."

	| class definition |
	self skipUnlessLoadsAreLogged.
	class := self
		         createClassNamed: self savedClassName
		         superclassName: 'Object'
		         slots: #( rescued )
		         classSlots: #(  ).
	self inSessionNamed: 'lost' do: [
			definition := class asEpiceaRingDefinition.
			self withoutEpiceaDuring: [ class addSlot: #more asSlot ].
			EpMonitor current
				addEvent: (EpClassAddition class: class asEpiceaRingDefinition);
				addEvent: (EpClassModification oldClass: definition newClass: class asEpiceaRingDefinition) ].
	self removeFixtureClasses.

	self assertRestoresOnlyWhenForcedTheSlotsOf: (self loadClassNamed: self savedClassName)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testNothingIsLostOnceTheImageIsSaved [
	"A save without quitting logs a snapshot in the session in progress, the save point from then on: the image saved went on without what earlier sessions lost."

	| class |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'rescuedValue ^ 42' classified: 'rescuing' ].
	self removeSelector: #rescuedValue from: class.
	self assert: ((self dataFrom: self list) at: #lostCount) equals: 1.
	EpMonitor current sessionSnapshot.
	self assert: (self summaryFrom: self list) equals: 'No session ran since the image was last saved, so it lost nothing.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testPackageSearchSaysWhatThePackageLost [
	"In every run of the lost-changes eval, the agent's first call was package_search on the package, and nothing in the answer said the work on it was gone."

	self loseAMethod.
	self assert: ((self summaryOf: 'package_search' with: { (#query -> self generatedPackageName) }) endsWith:
			 (self noticeOfOneChangeTo: self generatedPackageName))
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testReadsTheSavedSessionPastItsSave [
	"The session that saved went on in its own file: what it wrote before the save is in the image, what it wrote after is lost."

	| class data savedLog |
	class := self savedClass.
	savedLog := self logNamed: 'saved' startingAt: (OmReference globalName: 'older' localName: '7').
	self inSessionLoggedTo: savedLog do: [
			class compile: 'savedValue ^ 1' classified: 'accessing'.
			class compile: 'rescuedValue ^ 2' classified: 'accessing' ].
	self removeSelector: #savedValue from: class.
	self removeSelector: #rescuedValue from: class.
	data := self dataFrom: self list.
	self assert: (data at: #sessions) equals: #( 'saved.ombu' ).
	self assert: ((data at: #changes) collect: [ :each | each at: #element ]) equals: { (self savedClassName , '>>rescuedValue') }
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRefusesAChangeTheImageMadeSinceItsSave [
	"Restoring would discard what the session in progress made: the list shows both, restore refuses unless forced."

	| change class result |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'value ^ 1' classified: 'accessing' ].
	self withoutEpiceaDuring: [ class compile: 'value ^ 0' classified: 'accessing' ].
	class compile: 'value ^ 2' classified: 'accessing'.
	change := ((self dataFrom: self list) at: #changes) first.
	self assert: (change at: #conflict) equals: 'The image changed it since it was saved: restoring discards that change.'.
	self assert: (change at: #inImage) equals: 'value ^ 2'.
	result := self restore: #(  ).
	self assert: (self resultIndicatesError: result).
	self assert: (self summaryFrom: result) equals: (String streamContents: [ :stream |
				 stream << 'Restored no lost change.' << String lf << self savedClassName
				 << '>>value: The image changed it since it was saved: force restores it anyway, discarding that change.' ]).
	self assert: (class >> #value) sourceCode equals: 'value ^ 2'.
	result := self restore: { (#force -> true) }.
	self assert: (self summaryFrom: result) equals: 'Restored 1 lost change.'.
	self assert: (class >> #value) sourceCode equals: 'value ^ 1'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRefusesBringingBackWhatTheImageRemovedSince [
	"Removing what a lost session added leaves the image as it was saved, and only the history of the session in progress tells that from a loss: restoring would bring back what was removed, so it is refused unless forced."

	| class |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'rescuedValue ^ 42' classified: 'accessing' ].
	self removeSelector: #rescuedValue from: class.
	class compile: 'rescuedValue ^ 7' classified: 'accessing'.
	class removeSelector: #rescuedValue.
	self
		assert: (((self dataFrom: self list) at: #changes) first at: #conflict)
		equals: 'The image removed it since it was saved: restoring brings it back.'.
	self assert: (self resultIndicatesError: (self restore: #(  ))).
	self deny: (class includesSelector: #rescuedValue)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRepositoryChangeListSaysWhatItsPackagesLost [
	"The image matches the repository's files and git sees no change: what the image lost is on neither side. The repository has no checkout to compare with, so the export is of one whose packages the image lacks."

	| export repository |
	self loseAMethod.
	repository := self
		              newRepositoryNamed: 'MCP Lost Change Notice Repository'
		              location: FileLocator imageDirectory
		              packageNames: { self generatedPackageName }.
	export := MCPExportRepositoryCommand repository: (self
			           newRepositoryNamed: 'MCP Lost Change Notice Export'
			           location: FileLocator imageDirectory
			           packageNames: #( 'MCPNoSuchPackage' )).
	self
		assert: (MCPToolListRepositoryChanges new
				 summaryForChangesOf: repository
				 imageModifiedPackages: #(  )
				 modifiedPaths: #(  )
				 export: export)
		equals:
			'Repository MCP Lost Change Notice Repository has no uncommitted changes: the image matches its files and git sees none.'
			, (self noticeOfOneChangeTo: self generatedPackageName)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAChangedSubclassAfterTheRenamingOfItsSuperclass [
	"The renaming, restored first and alone, gives the subclass the image has another definition than at the save. It is no change of the session in progress, so nothing conflicts."

	| result subclass superclass |
	superclass := self savedClass.
	self withoutEpiceaDuring: [ self createLoggedClassNamed: self subclassName superclassName: self savedClassName slots: #(  ) ].
	self inSessionNamed: 'lost' do: [
			self callToolNamed: 'class_update' withArguments: {
					(#name -> self subclassName).
					(#slots -> { (#add -> #( 'later' )) } asDictionary) } asDictionary.
			superclass rename: self renamedClassName ].
	self removeFixtureClasses.
	self savedClass.
	self withoutEpiceaDuring: [ self createLoggedClassNamed: self subclassName superclassName: self savedClassName slots: #(  ) ].

	self withoutEpiceaDuring: [ self restore: { (#elements -> { self renamedClassName }) } ].
	self assert: (self classNamed: self subclassName) superclass name asString equals: self renamedClassName.
	result := self restore: #(  ).

	self assert: (self summaryFrom: result) equals: 'Restored 1 lost change.'.
	subclass := self classNamed: self subclassName.
	self assert: subclass slotNames equals: #( #later ).
	self assert: subclass superclass name asString equals: self renamedClassName
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassALostSessionAddedAndRenamed [

	| class data |
	self inSessionNamed: 'lost' do: [
			class := self createLoggedClassNamed: self savedClassName.
			class compile: 'before ^ 1' classified: 'accessing'.
			class rename: self addedClassName ].
	self removeClassNamed: self addedClassName.
	data := self dataFrom: (self restore: #(  )).
	self assert: ((data at: #restored) collect: [ :each | (each at: #element) -> (each at: #change) ]) equals: {
			(self addedClassName -> 'class added').
			(self addedClassName , '>>before' -> 'method added') }
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassChangedAfterItWasBuiltAgain [
	"Pharo 13 ends the building of a class with an addition of it. The renaming of another class leaves no later change to explain that addition."

	| class data |
	class := self savedClass.
	self otherSavedClass.
	self inSessionNamed: 'lost' do: [
			self logInNoPackage: class from: class asEpiceaRingDefinition.
			EpMonitor current addEvent: (EpClassAddition class: class asEpiceaRingDefinition).
			(self classNamed: self otherSavedClassName) rename: self renamedClassName.
			self addSlot: 'own' toClassNamed: self savedClassName ].
	self removeFixtureClasses.
	class := self savedClass.
	self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: class slotNames hasSameElements: #( own ).
	self assert: class package name asString equals: self generatedPackageName.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassMadeAgainUnderTheNameOfARemovedOne [
	"The new class has nothing of the one that the lost session removed."

	| class data |
	self otherSavedClass.
	self inSessionNamed: 'lost' do: [
			(self classNamed: self otherSavedClassName) removeFromSystem.
			class := self createLoggedClassNamed: self otherSavedClassName.
			class comment: 'New.'.
			class compile: 'rescued ^ 1' classified: 'accessing' ].
	self removeFixtureClasses.
	self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	class := self classNamed: self otherSavedClassName.
	self assertCollection: class localSelectors hasSameElements: #( rescued ).
	self assert: class comment equals: 'New.'.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassMovedToAnotherTag [
	"A move records the class's definition after it, not before, so restoring it moves the class back without telling a conflict."

	| change |
	self savedClass.
	self inSessionNamed: 'lost' do: [
			self callToolNamed: 'class_update' withArguments: {
					(#name -> self savedClassName).
					(#tag -> 'Moved') } asDictionary ].
	self withoutEpiceaDuring: [
			self callToolNamed: 'class_update' withArguments: {
					(#name -> self savedClassName).
					(#tag -> self generatedTagName) } asDictionary ].
	change := ((self dataFrom: self list) at: #changes) first.
	self assert: (change at: #element) equals: self savedClassName.
	self assert: (change at: #change) equals: 'class modified'.
	self deny: (change includesKey: #conflict).
	self restore: #(  ).
	self assert: (self classNamed: self savedClassName) mcpTagName equals: 'Moved'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassSideSlotOfATrait [
	"Epicea logs it as a change to the class side alone, and before Pharo 15 it installs the instance side alone."

	| data trait |
	self savedClassWithTrait.
	self inSessionNamed: 'lost' do: [
			self addClassSlot: 'more' toClassNamed: self savedTraitName.
			self addSlot: 'own' toClassNamed: self otherSavedClassName ].
	self removeFixtureClasses.
	self savedClassWithTrait.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: ((data at: #restored) collect: [ :each | each at: #element ]) hasSameElements: {
			self savedTraitName.
			self otherSavedClassName }.
	trait := self classNamed: self savedTraitName.
	self assertCollection: trait slotNames hasSameElements: #( shared ).
	self assert: (trait classSide hasSlotNamed: #more).
	self assert: ((self classNamed: self otherSavedClassName) hasSlotNamed: #own).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassThatTookTheNameOfARemovedOneInTwoSessions [

	self assertTheOtherHasTheNameOfTheRemovedClassAfter: [ self removeSavedClassAndGiveItsNameToTheOther ]
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassThatTookTheNameOfARenamedAndRemovedOne [
	"The saved class goes, under the name the lost session gave it last, and the new one stays."

	| class data |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			class rename: self renamedClassName.
			(self createLoggedClassNamed: self savedClassName superclassName: 'Object' slots: #(  ))
				compile: 'taken ^ 1'
				classified: 'accessing'.
			class removeFromSystem ].
	self removeClassNamed: self savedClassName.
	class := self savedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self deny: (self class environment includesKey: self renamedClassName asSymbol).
	self deny: (self classNamed: self savedClassName) identicalTo: class.
	self assertCollection: (self classNamed: self savedClassName) localSelectors hasSameElements: #( taken ).
	self
		assert: (self summaryFrom: self list)
		equals: 'Nothing is lost: the image holds every change of the 1 session since it was last saved.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassThatTookTheNameOfARenamedOne [
	"The image still has the renamed class under its old name, with the definition of the new one: it is not the new class. The renamed class became a subclass of it, so neither can wait for the other."

	| class data |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			class rename: self renamedClassName.
			(self createLoggedClassNamed: self savedClassName superclassName: 'Object' slots: #(  ))
				compile: 'taken ^ 1'
				classified: 'accessing'.
			self callToolNamed: 'class_update' withArguments: {
					(#name -> self renamedClassName).
					(#superclass -> self savedClassName) } asDictionary ].
	self removeClassNamed: self renamedClassName.
	self removeClassNamed: self savedClassName.
	class := self savedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	self assert: class superclass identicalTo: (self classNamed: self savedClassName).
	self assert: (class includesSelector: #value).
	self assertCollection: (self classNamed: self savedClassName) localSelectors hasSameElements: #( taken ).
	self
		assert: (self summaryFrom: self list)
		equals: 'Nothing is lost: the image holds every change of the 1 session since it was last saved.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAClassWhoseTraitALaterSessionChanged [
	"Pharo 13 logs the classes that use the trait as added when it changes the slots of the trait."

	| class data |
	self savedClassWithTrait.
	self inSessionNamed: 'first' do: [ self addSlot: 'own' toClassNamed: self otherSavedClassName ].
	self removeFixtureClasses.
	self savedClassWithTrait.
	self inSessionNamed: 'second' do: [ self addSlot: 'more' toClassNamed: self savedTraitName ].
	self removeFixtureClasses.
	class := self savedClassWithTrait.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: class slotNames hasSameElements: #( own shared more ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresANewClassBuiltAgainForItsTrait [
	"Pharo 13 builds a class again as in no package when its trait has a class-side slot, and then logs it as added once more."

	| data |
	self savedTraitWithClassSlot.
	self inSessionNamed: 'lost' do: [
			(self classCreationNamed: self addedClassName superclassName: 'Object')
				traits: { self savedTraitName };
				buildClass.
			self createLoggedClassNamed: self subclassName superclassName: self addedClassName slots: #(  ).
			self addSlot: 'own' toClassNamed: self addedClassName ].
	self removeFixtureClasses.
	self savedTraitWithClassSlot.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: (self classNamed: self addedClassName) slotNames hasSameElements: #( own ).
	self assert: (self classNamed: self subclassName) superclass identicalTo: (self classNamed: self addedClassName)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresANewClassChangedAsSoonAsItWasMade [
	"Pharo 13 logs the class as added a second time before the change of its superclass. The image did not have it at the save."

	| class data |
	self savedClass.
	self inSessionNamed: 'lost' do: [
			self createLoggedClassNamed: self addedClassName superclassName: self savedClassName slots: #(  ).
			self setSuperclassOf: self addedClassName to: 'Object'.
			self addSlot: 'own' toClassNamed: self addedClassName ].
	self removeFixtureClasses.
	self savedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	class := self classNamed: self addedClassName.
	self assert: class superclass identicalTo: Object.
	self assert: class slotNames equals: #( own ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresANewClassLoggedAgainAtTheEndOfItsBuilding [
	"The addition that ends the building of a class on Pharo 13 leaves the one that a session made, though a change of the class follows it."

	| data |
	self inSessionNamed: 'lost' do: [
			| class subclass definition |
			class := self createLoggedClassNamed: self addedClassName.
			subclass := self createLoggedClassNamed: self subclassName superclassName: self addedClassName slots: #(  ).
			definition := class asEpiceaRingDefinition.
			EpMonitor current addEvent: (EpClassAddition class: subclass asEpiceaRingDefinition).
			self logInNoPackage: class from: definition.
			EpMonitor current
				addEvent: (EpClassAddition class: definition);
				addEvent: (EpClassModification oldClass: definition newClass: definition) ].
	self removeFixtureClasses.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: (self classNamed: self addedClassName) slotNames hasSameElements: #( rescued ).
	self assert: (self classNamed: self subclassName) superclass identicalTo: (self classNamed: self addedClassName)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresANewClassThatPharoBuiltAgainOnce [

	self assertRestoresANewClassBuiltAgainOnceWithComment: nil
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresANewClassUnderTheNameOfOneThatALaterSessionStillKnew [
	"In both sessions the other saved class takes the name of the removed one, and a new class that of the other."

	| data other step |
	self savedClass.
	self otherSavedClass.
	step := [
		        self removeSavedClassAndGiveItsNameToTheOther.
		        (self createLoggedClassNamed: self otherSavedClassName) compile: 'fresh ^ 1' classified: 'accessing' ].
	self inSessionNamed: 'first' do: step.
	self removeFixtureClasses.
	self savedClass.
	self otherSavedClass.
	self inSessionNamed: 'second' do: step.
	self removeFixtureClasses.
	self savedClass.
	other := self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self savedClassName) identicalTo: other.
	self assertCollection: other localSelectors hasSameElements: #( value other taken ).
	self assertCollection: (self classNamed: self otherSavedClassName) localSelectors hasSameElements: #( fresh ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresANewClassWithACommentThatPharoBuiltAgainOnce [

	self assertRestoresANewClassBuiltAgainOnceWithComment: 'About the class'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresARemoval [

	| class data result |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class removeSelector: #value ].
	self withoutEpiceaDuring: [ class compile: 'value ^ 0' classified: 'accessing' ].
	data := self dataFrom: self list.
	self assert: ((data at: #changes) first at: #change) equals: 'method removed'.
	result := self restore: #(  ).
	self assert: (self summaryFrom: result) equals: 'Restored 1 lost change.'.
	self deny: (class includesSelector: #value)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresARenamedClassWithTheChangesMadeBeforeAndAfter [
	"The class goes by its new name in the list. The image still has it under the old one, and a restore renames it."

	| class data result |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			class compile: 'value ^ 1' classified: 'accessing'.
			class class compile: 'make ^ self new' classified: 'making'.
			class rename: self addedClassName.
			class compile: 'after ^ 2' classified: 'accessing'.
			class comment: 'Renamed.' ].
	self withoutEpiceaDuring: [
			class
				rename: self savedClassName;
				comment: '';
				compile: 'value ^ 0' classified: 'accessing';
				removeSelector: #after.
			class class removeSelector: #make ].

	result := self restore: #(  ).
	data := self dataFrom: result.
	self assert: ((data at: #restored) collect: [ :each | (each at: #element) -> (each at: #change) ]) equals: {
			(self addedClassName -> ('class renamed from ' , self savedClassName)).
			(self addedClassName -> 'comment changed').
			(self addedClassName , '>>value' -> 'method modified').
			(self addedClassName , ' class>>make' -> 'method added').
			(self addedClassName , '>>after' -> 'method added') }.
	self assert: (self classNamed: self addedClassName) identicalTo: class.
	self assert: class comment equals: 'Renamed.'.
	self assert: (class >> #value) sourceCode equals: 'value ^ 1'.
	self
		assert: (self summaryFrom: self list)
		equals: 'Nothing is lost: the image holds every change of the 1 session since it was last saved.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresARenamedSubclassAndTheOneThatTookItsNameOnceTheirSuperclassIsRestored [
	"Pharo 13 builds the subclass again to restore its superclass, and logs it as added under the name it had at the save. The session in progress did not make a class of that name."

	| class data subclass |
	self savedClass.
	self savedSubclass.
	self inSessionNamed: 'lost' do: [
			self addSlot: 'more' toClassNamed: self savedClassName.
			(self classNamed: self subclassName) rename: self renamedClassName.
			(self createLoggedClassNamed: self subclassName) comment: 'New.' ].
	self removeFixtureClasses.
	self savedClass.
	subclass := self savedSubclass.

	self restore: { (#elements -> self savedClassName) }.
	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self renamedClassName) identicalTo: subclass.
	class := self classNamed: self subclassName.
	self assert: class slotNames equals: #( rescued ).
	self assert: class comment equals: 'New.'.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresARenamedSubclassOnceTheImageChangedItsSuperclass [
	"Pharo 13 logs the subclass as added when it changes the slots of its superclass. It is still the class to rename."

	| class data |
	self savedClass.
	class := self savedSubclass.
	self inSessionNamed: 'lost' do: [ class rename: self renamedClassName ].
	self removeFixtureClasses.
	self savedClass.
	class := self savedSubclass.
	self addSlot: 'more' toClassNamed: self savedClassName.

	data := self dataFrom: (self restore: { (#force -> true) }).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	self assertCollection: class localSelectors hasSameElements: #( other ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresARenamedSubclassOnceTheNameOfItsSuperclassIsRestored [
	"The image names the superclass by its new name and the subclass by its old one: nothing conflicts."

	| class data |
	self savedClass.
	self savedSubclass.
	self inSessionNamed: 'lost' do: [
			self addSlot: 'own' toClassNamed: self subclassName.
			(self classNamed: self subclassName) rename: self renamedClassName.
			(self classNamed: self savedClassName) rename: self addedClassName ].
	self removeFixtureClasses.
	self savedClass.
	class := self savedSubclass.

	self restore: { (#elements -> self addedClassName) }.
	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: class name asString equals: self renamedClassName.
	self assert: class superclass name asString equals: self addedClassName.
	self assertCollection: class slotNames hasSameElements: #( own ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresARenamingOfAClassTheImageChangedOnlyWhenForced [
	"The image changed the class under its name at the save. It is still the class to rename, not the new one of that name."

	| class data |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			class rename: self renamedClassName.
			self createLoggedClassNamed: self savedClassName ].
	self removeFixtureClasses.
	class := self savedClass.
	self addSlot: 'more' toClassNamed: self savedClassName.

	self assert: ((self errorFrom: (self restore: #(  ))) at: #errorCode) equals: 'LostChangesNotRestored'.
	self assert: (self classNamed: self savedClassName) identicalTo: class.

	data := self dataFrom: (self restore: { (#force -> true) }).
	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	self assertEmpty: (self classNamed: self savedClassName) localSelectors.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASavedClassThatTookTheNameOfARemovedOne [
	"The class removed is not the one that has its name now."

	| class data other |
	class := self savedClass.
	other := self otherSavedClass.
	self inSessionNamed: 'lost' do: [
			class compile: 'value ^ 1' classified: 'accessing'.
			class removeFromSystem.
			other rename: self savedClassName.
			other compile: 'taken ^ 1' classified: 'accessing' ].
	self removeFixtureClasses.
	self savedClass.
	other := self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self savedClassName) identicalTo: other.
	self assertCollection: other localSelectors hasSameElements: #( value other taken ).
	self assert: (other >> #value) sourceCode equals: 'value ^ 0'.
	self deny: (self class environment includesKey: self otherSavedClassName asSymbol).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASavedClassThatTookTheNameOfARenamedOne [
	"The image has both classes, each under a name that another one had or has."

	| class data other |
	class := self savedClass.
	other := self otherSavedClass.
	self inSessionNamed: 'lost' do: [
			class rename: self renamedClassName.
			other rename: self savedClassName.
			other compile: 'taken ^ 1' classified: 'accessing' ].
	self removeFixtureClasses.
	class := self savedClass.
	other := self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	self assert: (self classNamed: self savedClassName) identicalTo: other.
	self assertCollection: class localSelectors hasSameElements: #( value ).
	self assertCollection: other localSelectors hasSameElements: #( value other taken ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASlotAddedToASavedClass [
	"Pharo 13 logs the class it builds for that as added, just before it logs the change: the class was in the image all along, and nothing conflicts."

	| class data |
	self savedClass.
	self inSessionNamed: 'lost' do: [
			self callToolNamed: 'class_update' withArguments: {
					(#name -> self savedClassName).
					(#slots -> { (#add -> #( 'rescued' )) } asDictionary) } asDictionary ].
	self removeClassNamed: self savedClassName.
	self savedClass.
	data := self dataFrom: (self restore: #(  )).
	self
		assert: ((data at: #restored) collect: [ :each | (each at: #element) -> (each at: #change) ])
		equals: { (self savedClassName -> 'class modified') }.
	class := self classNamed: self savedClassName.
	self assert: class slotNames equals: #( #rescued )
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassALaterSessionLeftAsItWas [
	"Pharo 13 logs the subclass as added when it changes the slots of its superclass, which changes nothing of what the earlier session made of the subclass."

	| class data subclass |
	self savedClass.
	self savedSubclass.
	self inSessionNamed: 'first' do: [ self addSlot: 'own' toClassNamed: self subclassName ].
	self removeFixtureClasses.
	self savedClass.
	self savedSubclass.
	self inSessionNamed: 'second' do: [ self addSlot: 'more' toClassNamed: self savedClassName ].
	self removeFixtureClasses.
	class := self savedClass.
	subclass := self savedSubclass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: class slotNames hasSameElements: #( more ).
	self assertCollection: subclass slotNames hasSameElements: #( own ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassALaterSessionMovedBelowATrait [
	"Pharo builds the subclass again and logs it as modified, but only the way it writes the class side changes."

	| class subclass other data |
	self savedClass.
	self savedSubclass.
	self savedClassWithTrait.
	self inSessionNamed: 'first' do: [ self addSlot: 'own' toClassNamed: self subclassName ].
	self removeFixtureClasses.
	self savedClass.
	self savedSubclass.
	self savedClassWithTrait.
	self inSessionNamed: 'second' do: [ self setSuperclassOf: self savedClassName to: self otherSavedClassName ].
	self removeFixtureClasses.
	class := self savedClass.
	subclass := self savedSubclass.
	other := self savedClassWithTrait.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: class superclass identicalTo: other.
	self assertCollection: subclass slotNames hasSameElements: #( own ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassALaterSessionMovedWithItsSuperclass [
	"Pharo 13 logs the subclass as added when it changes a class that the later session put above it, and the image has that class elsewhere."

	| other subclass data |
	self savedClass.
	self savedSubclass.
	self otherSavedClass.
	self inSessionNamed: 'first' do: [ self addSlot: 'own' toClassNamed: self subclassName ].
	self removeFixtureClasses.
	self savedClass.
	self savedSubclass.
	self otherSavedClass.
	self inSessionNamed: 'second' do: [
			self setSuperclassOf: self savedClassName to: self otherSavedClassName.
			self addSlot: 'more' toClassNamed: self otherSavedClassName ].
	self removeFixtureClasses.
	self savedClass.
	subclass := self savedSubclass.
	other := self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: subclass superclass superclass identicalTo: other.
	self assertCollection: other slotNames hasSameElements: #( more ).
	self assertCollection: subclass slotNames hasSameElements: #( own ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassChangedAfterItsSuperclass [
	"Pharo 13 logs the subclass as added when it changes the slots of its superclass. The image had it at the save."

	| class data |
	self savedClass.
	class := self savedSubclass.
	self inSessionNamed: 'lost' do: [
			self addSlot: 'more' toClassNamed: self savedClassName.
			self addSlot: 'own' toClassNamed: self subclassName.
			class rename: self renamedClassName ].
	self removeFixtureClasses.
	self savedClass.
	class := self savedSubclass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	self assertCollection: class localSelectors hasSameElements: #( other ).
	self assert: (class allSlots collect: [ :each | each name ] as: Array) equals: #( more own ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassChangedAfterTheRenamingOfItsSuperclass [
	"The definition the change records first already has the new name, and the image has the old one: nothing conflicts."

	| data subclass superclass |
	superclass := self savedClass.
	self withoutEpiceaDuring: [
		subclass := self createLoggedClassNamed: self subclassName superclassName: self savedClassName slots: #(  ) ].
	self inSessionNamed: 'lost' do: [
			superclass rename: self renamedClassName.
			self callToolNamed: 'class_update' withArguments: {
					(#name -> self subclassName).
					(#slots -> { (#add -> #( 'later' )) } asDictionary) } asDictionary ].
	self removeClassNamed: self subclassName.
	self removeClassNamed: self renamedClassName.
	self savedClass.
	self withoutEpiceaDuring: [ self createLoggedClassNamed: self subclassName superclassName: self savedClassName slots: #(  ) ].

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	subclass := self classNamed: self subclassName.
	self assert: subclass slotNames equals: #( #later ).
	self assert: subclass superclass name asString equals: self renamedClassName
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassOfAClassThatGotATrait [
	"Pharo writes that the class side of the subclass has no slots before its superclass gets the trait, and not after. A trait without slots leaves no trace of it in the history."

	| class subclass data |
	self savedClass.
	self savedSubclass.
	self savedTraitWithSlots: #(  ).
	self inSessionNamed: 'lost' do: [
			self addSlot: 'own' toClassNamed: self subclassName.
			self callToolNamed: 'class_update' withArguments: {
					(#name -> self savedClassName).
					(#traits -> { self savedTraitName }) } asDictionary ].
	self removeFixtureClasses.
	class := self savedClass.
	subclass := self savedSubclass.
	self savedTraitWithSlots: #(  ).

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (class traits collect: [ :each | each name asString ] as: Array) equals: { self savedTraitName }.
	self assertCollection: subclass slotNames hasSameElements: #( own ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassOfAClassWhoseClassSideChanged [
	"Pharo 13 logs the subclass as added, then the change to the class side twice, with the package tag between them."

	| class data |
	self savedClass.
	self savedSubclass.
	self inSessionNamed: 'lost' do: [
			self callToolNamed: 'class_update' withArguments: {
					(#name -> self savedClassName).
					(#tag -> 'Other') } asDictionary.
			(self classNamed: self savedClassName) class addInstVarNamed: 'shared'.
			(self classNamed: self subclassName) rename: self renamedClassName ].
	self removeFixtureClasses.
	self savedClass.
	class := self savedSubclass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: class name asString equals: self renamedClassName.
	self assertCollection: class localSelectors hasSameElements: #( other ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassOnceItsSuperclassIsRestored [
	"Pharo 13 logs the subclass as added while the superclass is restored: the session in progress did not change it."

	| data subclass |
	self savedClass.
	self savedSubclass.
	self inSessionNamed: 'lost' do: [
			self addSlot: 'own' toClassNamed: self subclassName.
			self addSlot: 'more' toClassNamed: self savedClassName ].
	self removeFixtureClasses.
	self savedClass.
	subclass := self savedSubclass.

	self restore: { (#elements -> self savedClassName) }.
	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: subclass slotNames hasSameElements: #( own ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassUnderTheNewNameOfItsSuperclass [
	"Pharo logs the renaming of a class, and nothing for its subclasses, whose definitions still name it as it was. A class made later under the old name is another one."

	| data subclass |
	self inSessionNamed: 'lost' do: [
			(self createLoggedClassNamed: self addedClassName) compile: 'value ^ 1' classified: 'accessing'.
			subclass := self createLoggedClassNamed: self subclassName superclassName: self addedClassName slots: #(  ).
			subclass compile: 'value ^ 2' classified: 'accessing'.
			(self classNamed: self addedClassName) rename: self renamedClassName.
			self createLoggedClassNamed: self addedClassName ].
	self removeFixtureClasses.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	subclass := self classNamed: self subclassName.
	self assert: subclass superclass name asString equals: self renamedClassName.
	self assert: (subclass >> #value) sourceCode equals: 'value ^ 2'.
	self assert: (self classNamed: self addedClassName) superclass equals: Object.
	self
		assert: (self summaryFrom: self list)
		equals: 'Nothing is lost: the image holds every change of the 1 session since it was last saved.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASubclassWhoseSuperclassesUseATraitALaterSessionChanged [
	"Pharo 13 logs the subclass as added once for each of the superclasses that use the trait."

	| data subclass |
	self savedSubclassWithTraitTwice.
	self inSessionNamed: 'first' do: [ self addSlot: 'own' toClassNamed: self subclassName ].
	self removeFixtureClasses.
	self savedSubclassWithTraitTwice.
	self inSessionNamed: 'second' do: [ self addSlot: 'more' toClassNamed: self savedTraitName ].
	self removeFixtureClasses.
	subclass := self savedSubclassWithTraitTwice.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assertCollection: subclass slotNames hasSameElements: #( own ).
	self assertCollection: (self classNamed: self savedTraitName) slotNames hasSameElements: #( more ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresASuperclassThatTookTheNameOfTheOneBefore [
	"The definition reads as the one the image has, and names another class."

	| data other subclass |
	self savedClass.
	self savedSubclass.
	self otherSavedClass.
	self inSessionNamed: 'lost' do: [
			(self classNamed: self savedClassName) rename: self renamedClassName.
			(self classNamed: self otherSavedClassName) rename: self savedClassName.
			self setSuperclassOf: self subclassName to: self savedClassName ].
	self removeFixtureClasses.
	self savedClass.
	subclass := self savedSubclass.
	other := self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: other name equals: self savedClassName asSymbol.
	self assert: subclass superclass identicalTo: other.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAgainAClassThatTookTheNameOfARemovedOne [
	"A restore sets the class to remove aside under a name of its own. The image was killed before it was saved."

	self assertTheOtherHasTheNameOfTheRemovedClassAfter: [
			| class other |
			class := self classNamed: self savedClassName.
			other := self classNamed: self otherSavedClassName.
			class rename: self savedClassName , 'Renamed'.
			other rename: self savedClassName.
			other compile: 'taken ^ 1' classified: 'accessing'.
			class removeFromSystem ]
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresAgainWhenTheRestoreStoppedBeforeTheRemoval [

	self assertTheOtherHasTheNameOfTheRemovedClassAfter: [
			(self classNamed: self savedClassName) rename: self savedClassName , 'Renamed'.
			(self classNamed: self otherSavedClassName) rename: self savedClassName ]
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresClassesToTheirPackagesWhenTheRestoreIsLostToo [
	"Pharo 13 builds each class again for its trait, and logs it once as in no package."

	| data names |
	names := {
		         self savedClassName.
		         self otherSavedClassName }.
	self savedClassesBuiltTwice.
	self inSessionNamed: 'lost' do: [ names do: [ :each | self addSlot: 'own' toClassNamed: each ] ].
	self removeFixtureClasses.
	self savedClassesBuiltTwice.
	self inSessionNamed: 'restored' do: [ self restore: #(  ) ].
	self removeFixtureClasses.
	self savedClassesBuiltTwice.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	names do: [ :each |
			self assertCollection: (self classNamed: each) slotNames hasSameElements: #( own ).
			self assert: (self classNamed: each) package name asString equals: self generatedPackageName ].
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresEveryLostChangeInAnOrderThatWorks [
	"The class added is defined before its comment is set and its method compiled, whatever order they were made in."

	| added class data result |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			added := self createLoggedClassNamed: self addedClassName.
			class compile: 'value ^ 1' classified: 'accessing'.
			added compile: 'rescued ^ rescued' classified: 'accessing'.
			added comment: 'A class a lost session added.' ].
	self removeClassNamed: self addedClassName.
	self withoutEpiceaDuring: [ class compile: 'value ^ 0' classified: 'accessing' ].
	result := self restore: #(  ).
	data := self dataFrom: result.
	self assert: (self summaryFrom: result) equals: 'Restored 4 lost changes.'.
	self assert: ((data at: #restored) collect: [ :each | (each at: #element) -> (each at: #change) ]) equals: {
			(self addedClassName -> 'class added').
			(self addedClassName -> 'comment changed').
			(self savedClassName , '>>value' -> 'method modified').
			(self addedClassName , '>>rescued' -> 'method added') }.
	added := self classNamed: self addedClassName.
	self assert: (added hasSlotNamed: #rescued).
	self assert: added comment equals: 'A class a lost session added.'.
	self assert: (added >> #rescued) sourceCode equals: 'rescued ^ rescued'.
	self assert: (class >> #value) sourceCode equals: 'value ^ 1'.
	self
		assert: (self summaryFrom: self list)
		equals: 'Nothing is lost: the image holds every change of the 1 session since it was last saved.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresOnlyTheElementsNamed [
	"An element is named as the list writes it, give or take blanks and a #."

	| class result |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			class compile: 'first ^ 1' classified: 'accessing'.
			class compile: 'second ^ 2' classified: 'accessing' ].
	self removeSelector: #first from: class.
	self removeSelector: #second from: class.
	result := self restore: { (#elements -> { (self savedClassName , ' >> #first') }) }.
	self assert: (self summaryFrom: result) equals: 'Restored 1 lost change.'.
	self assert: (class includesSelector: #first).
	self deny: (class includesSelector: #second)
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresOverWhatTheSessionInProgressLoaded [
	"Loading a project again gives its lost changes their classes back, and is no change of the session's own that restoring would discard."

	| class |
	self skipUnlessLoadsAreLogged.
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'value ^ 1' classified: 'accessing' ].
	self withoutEpiceaDuring: [ class compile: 'value ^ 0' classified: 'accessing' ].
	self logLoadMaking: (EpMethodAddition method: (self methodDefinitionOf: #value returning: 0)) in: EpMonitor current log.
	self assert: (self summaryFrom: (self restore: #(  ))) equals: 'Restored 1 lost change.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresTheLastNameThatTwoSessionsGaveAClass [

	| class data |
	class := self savedClass.
	self inSessionNamed: 'first' do: [
			class rename: self renamedClassName.
			class compile: 'first ^ 1' classified: 'accessing' ].
	self removeFixtureClasses.
	class := self savedClass.
	self inSessionNamed: 'second' do: [ class rename: self addedClassName ].
	self removeFixtureClasses.
	class := self savedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self addedClassName) identicalTo: class.
	self deny: (self class environment includesKey: self renamedClassName asSymbol).
	self assertCollection: class localSelectors hasSameElements: #( value first ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresTheNameOfARemovedClassOnceItsRemovalIsRestored [
	"The removal is of the class that the image has under that name: it changes nothing of the one that takes the name."

	| class data |
	self savedClass.
	self otherSavedClass.
	self inSessionNamed: 'lost' do: [
			(self classNamed: self savedClassName) rename: self renamedClassName.
			(self classNamed: self otherSavedClassName) rename: self savedClassName.
			(self classNamed: self renamedClassName) removeFromSystem ].
	self removeFixtureClasses.
	self savedClass.
	class := self otherSavedClass.

	self restore: { (#elements -> self renamedClassName) }.
	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self savedClassName) identicalTo: class.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresTwoClassesThatExchangedTheirNames [
	"Neither can take its new name before the other gives it away. Each keeps its own methods and comment."

	| class data other |
	class := self savedClass.
	other := self otherSavedClass.
	self inSessionNamed: 'lost' do: [
			class rename: self renamedClassName.
			other rename: self savedClassName.
			class rename: self otherSavedClassName.
			class compile: 'taken ^ 1' classified: 'accessing' ].
	self removeFixtureClasses.
	class := self savedClass.
	other := self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self otherSavedClassName) identicalTo: class.
	self assert: (self classNamed: self savedClassName) identicalTo: other.
	self assertCollection: class localSelectors hasSameElements: #( value taken ).
	self assertCollection: other localSelectors hasSameElements: #( value other ).
	self assert: other comment equals: 'Other.'.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresWhatALaterSessionMadeOfAClassAnEarlierOneRenamed [
	"The later session started from the same save, so it knows the class by its saved name."

	| class data |
	class := self savedClass.
	self inSessionNamed: 'first' do: [
			class rename: self renamedClassName.
			class compile: 'first ^ 1' classified: 'accessing' ].
	self removeFixtureClasses.
	class := self savedClass.
	self inSessionNamed: 'second' do: [
			class compile: 'value ^ 2' classified: 'accessing'.
			class class compile: 'second ^ 2' classified: 'accessing'.
			class comment: 'Second.'.
			self addSlot: 'more' toClassNamed: self savedClassName ].
	self removeFixtureClasses.
	class := self savedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	self deny: (self class environment includesKey: self savedClassName asSymbol).
	self assertCollection: class localSelectors hasSameElements: #( value first ).
	self assert: (class >> #value) sourceCode equals: 'value ^ 2'.
	self assertCollection: class class localSelectors hasSameElements: #( second ).
	self assert: class comment equals: 'Second.'.
	self assert: class slotNames asArray equals: #( more ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresWhatALaterSessionMadeOfAClassThatExchangedItsName [
	"The class exchanged its name with its subclass in the earlier session."

	| class data subclass |
	class := self savedClass.
	subclass := self savedSubclass.
	self inSessionNamed: 'first' do: [
			class rename: self renamedClassName.
			subclass rename: self savedClassName.
			class rename: self subclassName ].
	self removeFixtureClasses.
	self savedClass.
	self savedSubclass.
	self inSessionNamed: 'second' do: [ self addSlot: 'more' toClassNamed: self savedClassName ].
	self removeFixtureClasses.
	class := self savedClass.
	subclass := self savedSubclass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self subclassName) identicalTo: class.
	self assert: (self classNamed: self savedClassName) identicalTo: subclass.
	self assert: subclass superclass identicalTo: class.
	self assertCollection: class slotNames hasSameElements: #( more ).
	self assertEmpty: subclass slotNames.
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresWhatALaterSessionMadeOfAClassThatTookAName [
	"The earlier session gave the class the saved name of another one, which the later session still knew by that name."

	| class data other |
	class := self savedClass.
	other := self otherSavedClass.
	self inSessionNamed: 'first' do: [
			class rename: self renamedClassName.
			other rename: self savedClassName ].
	self removeFixtureClasses.
	self savedClass.
	self otherSavedClass.
	self inSessionNamed: 'second' do: [ self addSlot: 'more' toClassNamed: self otherSavedClassName ].
	self removeFixtureClasses.
	class := self savedClass.
	other := self otherSavedClass.

	data := self dataFrom: (self restore: #(  )).

	self assertEmpty: (data at: #notRestored).
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	self assert: (self classNamed: self savedClassName) identicalTo: other.
	self assertEmpty: class slotNames.
	self assertCollection: other slotNames hasSameElements: #( more ).
	self assert: ((self summaryFrom: self list) beginsWith: 'Nothing is lost')
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoresWhatItCanWhenTwoSessionsPutEachClassBelowTheOther [
	"Each session started from the same save. Pharo refuses a class below itself, so the later one is named as not restored."

	| class data other result |
	self savedClass.
	self otherSavedClass.
	self inSessionNamed: 'first' do: [ self setSuperclassOf: self savedClassName to: self otherSavedClassName ].
	self removeFixtureClasses.
	self savedClass.
	self otherSavedClass.
	self inSessionNamed: 'second' do: [ self setSuperclassOf: self otherSavedClassName to: self savedClassName ].
	self removeFixtureClasses.
	class := self savedClass.
	other := self otherSavedClass.

	result := self restore: #(  ).

	data := self dataFrom: result.
	self assert: (self summaryFrom: result) equals: 'Restored 1 of 2 lost changes; 1 could not be.'.
	self assert: ((data at: #notRestored) collect: [ :each | each at: #element ] as: Array) equals: { self otherSavedClassName }.
	self assert: class superclass identicalTo: other.
	self assert: other superclass identicalTo: Object
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testRestoringOneOfTwoClassesThatMovedLeavesNoConflict [
	"The class that had the name goes under its own new one, as the lost session left it, which is no change of the image to discard."

	| class data other |
	class := self savedClass.
	other := self otherSavedClass.
	self inSessionNamed: 'lost' do: [
			self addSlot: 'more' toClassNamed: self savedClassName.
			class rename: self renamedClassName.
			other rename: self savedClassName ].
	self removeFixtureClasses.
	class := self savedClass.
	other := self otherSavedClass.

	self restore: { (#elements -> { self savedClassName }) }.

	self assert: (self classNamed: self savedClassName) identicalTo: other.
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	data := self dataFrom: (self restore: #(  )).
	self assertEmpty: (data at: #notRestored).
	self assertCollection: class slotNames hasSameElements: #( more ).
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testSaysWhatTheImageAlreadyHolds [

	| class result |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'value ^ 1' classified: 'accessing' ].
	result := self restore: { (#elements -> { (self savedClassName , '>>value') }) }.
	self deny: (self resultIndicatesError: result).
	self
		assert: (self summaryFrom: result)
		equals:
		(String streamContents: [ :stream |
			 stream << 'Nothing to restore: the image already holds ' << self savedClassName << '>>value.' ])
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testSaysWhatToLoadBeforeRestoring [
	"A load brought the class after the save, and the history leaves that out. Restoring the rest first would leave its package changed, and the load would then skip it, so nothing is restored until the class is there, unless forced."

	| class loadFirst result |
	self inSessionNamed: 'lost' do: [
			class := self savedClass.
			class compile: 'value ^ 1' classified: 'accessing'.
			class compile: 'more ^ 2' classified: 'accessing'.
			self createLoggedClassNamed: self addedClassName ].
	self removeClassNamed: self savedClassName.
	self removeClassNamed: self addedClassName.

	loadFirst := '2 of them need {1}, which the image lacks, and the history leaves out what a load brings: load {2} before you restore.'
		             format: {
				             self savedClassName.
				             self generatedPackageName }.
	result := self list.
	self
		assert: (self summaryFrom: result)
		equals: 'Listed 3 lost changes, from 1 session since the image was last saved. ' , loadFirst.
	self denyEmpty: ((self dataFrom: result) at: #changes).
	((self dataFrom: result) at: #changes) do: [ :each | self deny: (each includesKey: #conflict) ].

	result := self restore: #(  ).
	self assert: ((self errorFrom: result) at: #errorCode) equals: 'LoadComesFirst'.
	self assert: (self summaryFrom: result) equals: 'Restored nothing yet, of 3 lost changes. ' , loadFirst
		, ' The load would not replace a package restored in part. If it cannot be loaded, force restores the others.'.
	self deny: (self class environment includesKey: self addedClassName asSymbol).

	result := self restore: { (#force -> true) }.
	self assert: (self summaryFrom: result) equals: 'Restored 1 of 3 lost changes; 2 could not be.'.
	self withoutEpiceaDuring: [ self savedClass ].
	self assert: (self summaryFrom: (self restore: #(  ))) equals: 'Restored 2 lost changes.'
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testSaysWhatToLoadWhenAnotherClassTookTheName [
	"A load brought the class after the save, and a lost session renamed it, then made another class of its name. The other one does not hold what the load brought."

	| class result |
	self inSessionNamed: 'lost' do: [
			self savedClass
				rename: self renamedClassName;
				compile: 'more ^ 2' classified: 'accessing'.
			self createLoggedClassNamed: self savedClassName ].
	self removeFixtureClasses.

	result := self restore: #(  ).

	self assert: ((self errorFrom: result) at: #errorCode) equals: 'LoadComesFirst'.
	self assert:
		((self summaryFrom: result) includesSubstring: ('2 of them need {1}, which the image lacks' format: { self savedClassName })).
	class := self savedClass.
	self assert: (self summaryFrom: (self restore: #(  ))) equals: 'Restored 3 lost changes.'.
	self assert: (self classNamed: self renamedClassName) identicalTo: class.
	self assertCollection: class localSelectors hasSameElements: #( value more ).
	self assertEmpty: (self classNamed: self savedClassName) localSelectors.
	self assertNothingIsLost
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testTheNoticeReadsEarlierSessionsOncePerImageSession [
	"Once a session is over its file no longer changes, so the first answer reads it and the next ones compare the image with what it read."

	self loseAMethod.
	self assertNoticeAboutSavedClass.
	(logDirectory / 'lost.ombu') delete.
	self assertNoticeAboutSavedClass
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testTheNoticeSaysNothingOfAChangeTheImageReplacedSince [
	"Where the image changed the element since its save, it went on without the lost change: history_lost_change_list lists it as a conflict, and the other answers leave it to that list."

	| class |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [ class compile: 'value ^ 1' classified: 'accessing' ].
	self withoutEpiceaDuring: [ class compile: 'value ^ 0' classified: 'accessing' ].
	class compile: 'value ^ 2' classified: 'accessing'.
	self assert:
		(((self dataFrom: (self callToolNamed: 'history_lost_change_list' withArguments: Dictionary new)) at: #changes) first
			 includesKey: #conflict).
	self denyNoticeAboutSavedClass
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testTheNoticeSaysNothingOfWhatTheSessionInProgressRemoved [
	"Removing what a lost session added puts the element back as it was saved, which comparing it with the image cannot tell from losing it. The history of the session in progress tells, whether it changed the element before the answer that read it or after."

	| class |
	class := self savedClass.
	self inSessionNamed: 'lost' do: [
			class compile: 'first ^ 1' classified: 'accessing'.
			class compile: 'second ^ 2' classified: 'accessing' ].
	self removeSelector: #first from: class.
	self removeSelector: #second from: class.
	class compile: 'first ^ 3' classified: 'accessing'.
	class removeSelector: #first.
	self assertNoticeAboutSavedClass.
	class compile: 'second ^ 4' classified: 'accessing'.
	class removeSelector: #second.
	self denyNoticeAboutSavedClass
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testTheNoticeSaysNothingOnceRestored [

	self loseAMethod.
	self assertNoticeAboutSavedClass.
	self callToolNamed: 'history_lost_change_restore' withArguments: Dictionary new.
	self denyNoticeAboutSavedClass
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testTheNoticeSaysNothingOnceTheImageIsSaved [
	"A save without quitting logs a snapshot, the save point from then on: the image saved went on without what earlier sessions lost."

	self loseAMethod.
	self assertNoticeAboutSavedClass.
	EpMonitor current sessionSnapshot.
	self denyNoticeAboutSavedClass
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testTheNoticeSaysNothingWhenTheImageLostNothing [
	"No session ran since the save, or the image holds what one changed: the answers read as they would without a history."

	| class |
	class := self savedClass.
	self denyNoticeAboutSavedClass.
	self inSessionNamed: 'held' do: [ class compile: 'heldValue ^ 1' classified: 'accessing' ].
	self denyNoticeAboutSavedClass
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testTheToolsAreFoundButNotAdvertised [
	"Recovering is rare, so the tools wait in the history group for a search that names it."

	| found |
	found := ((self dataFrom:
		           (self callToolNamed: 'tool_search' withArguments: { (#query -> 'lost changes after a crash') } asDictionary)) at:
		          #tools) collect: [ :each | each at: #name ].
	#( 'history_lost_change_list' 'history_lost_change_restore' ) do: [ :name |
			| tool |
			tool := self toolRegistry toolNamed: name ifAbsent: [ self fail: name ].
			self assert: (found includes: name).
			self assert: tool groupName equals: MCPTool historyGroupName.
			self deny: (self toolRegistry isToolAdvertisedNamed: name) ]
]

{ #category : 'tests' }
MCPToolLostChangesTest >> testTheToolsTakeWhatTheyNeed [
	"No confirm: the list is the preview, and a restore acts. Nor a history directory: what is lost is defined by this image's own save."

	self assert: (MCPToolListLostChanges new inputSchema properties collect: [ :each | each name ] as: Array) equals: #( 'offset' ).
	self
		assert: (MCPToolRestoreLostChanges new inputSchema properties collect: [ :each | each name ] as: Array)
		equals: #( 'elements' 'force' )
]
