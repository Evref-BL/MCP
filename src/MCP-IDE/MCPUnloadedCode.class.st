"
What the files of a repository define and the image could not load, such as a class whose superclass the image lacks, or a method that extends a class it lacks. The image never had it, so an export must not take it for removed.

A definition that the image lacks counts when the image also lacks what it needs. What it needs can be missing because the image removed it. The files of the repository's packages say so: they define it, and nothing is missing to load it. The definition then went with it, and does not count.

This no longer says enough once the image gets what was missing, or when the image has another version of the class. So what could not be loaded is recorded at the end of each load that I know of:
- Monticello announces each load of versions, whether repository_reload, Metacello or Iceberg runs it.
- Iceberg does not announce that it loads the changes of a pull, a merge, a checkout of a branch or a discard. The working copy of an attached repository records these loads, as MCPAttachedWorkingCopy explains. A repository that Iceberg registered itself has another working copy: what such a load leaves out of it is recorded only when I am next asked about the repository.

What was loaded before I listened is looked for in the files when a repository is attached or gets packages. Whatever I find later is recorded too. The records go by package, since a load can come before any repository. A record counts while the files hold the same definition, and the image what it held then. It goes once the image gets the definition by any means: a later removal is then a removal.

An empty package can leave the image with its last class, and its files are then those of a package the image never had, for all that the image tells. So I listen to what Pharo announces, and keep the names of the classes removed from the packages of a repository.

	code := MCPUnloadedCode in: aRepository.
	code definitionsOf: aPackage in: definitionsInFiles lackedBy: definitionsInImage

The definitions come by what each defines, as MCPTakeHeadCommand>>definitionsOf: gives them.
"
Class {
	#name : 'MCPUnloadedCode',
	#superclass : 'Object',
	#instVars : [
		'repository',
		'steps',
		'packages',
		'fileDefinitions',
		'missingNames',
		'leftOutPaths'
	],
	#classVars : [
		'Records',
		'RemovedNames'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'event handling' }
MCPUnloadedCode class >> classAdded: anAnnouncement [
	"The image has the class now, so its record goes, with those of its methods. A method that extends a class of another package stays recorded until the image has it."

	| className |
	className := anAnnouncement classAdded name asSymbol.
	self removedNames do: [ :each | each remove: className ifAbsent: [ ] ].
	self records do: [ :records |
			(self isAbsent: { className } in: records) ifTrue: [
					(records keys select: [ :each | each first = className and: [ self isAbsent: each in: records ] ]) do: [ :each |
						records removeKey: each ] ] ]
]

{ #category : 'event handling' }
MCPUnloadedCode class >> classRemoved: anAnnouncement [
	"The class is obsolete by now, and before Pharo 12 it no longer knows its package."

	| packageName |
	packageName := (anAnnouncement packageAffected ifNil: [ ^ self ]) name asString.
	IceRepository repositories
		select: [ :each |
		each mcpHasCheckout and: [ each workingCopy packageNames anySatisfy: [ :other | other asString = packageName ] ] ]
		thenDo: [ :each | (self removedNames at: each ifAbsentPut: [ Set new ]) add: anAnnouncement classRemoved originalName asSymbol ]
]

{ #category : 'instance creation' }
MCPUnloadedCode class >> in: aRepository [

	^ self new initializeRepository: aRepository
]

{ #category : 'class initialization' }
MCPUnloadedCode class >> initialize [

	self subscribe
]

{ #category : 'private' }
MCPUnloadedCode class >> isAbsent: aKey in: records [
	"Whether it is recorded as something of which the image held nothing."

	^ records at: aKey ifPresent: [ :record | record last isNil ] ifAbsent: [ false ]
]

{ #category : 'event handling' }
MCPUnloadedCode class >> methodAdded: anAnnouncement [
	"The key is what Monticello answers for the description of a method."

	| method key |
	method := anAnnouncement methodAdded.
	key := {
		       method methodClass instanceSide name asSymbol.
		       method selector.
		       method methodClass isClassSide }.
	self records do: [ :records | (self isAbsent: key in: records) ifTrue: [ records removeKey: key ] ]
]

{ #category : 'private' }
MCPUnloadedCode class >> records [
	"By package name, then by what each defines: the definitions that files gave and the image could not load, with what the image held instead, or nil. The image has a package once, whatever checkouts hold it, and can have it before any is attached."

	^ Records ifNil: [ Records := Dictionary new ]
]

{ #category : 'private' }
MCPUnloadedCode class >> removedNames [
	"By repository, the classes that the image removed from its packages and does not have again."

	^ RemovedNames ifNil: [ RemovedNames := WeakIdentityKeyDictionary new ]
]

{ #category : 'class initialization' }
MCPUnloadedCode class >> subscribe [

	SystemAnnouncer uniqueInstance unsubscribe: self.
	SystemAnnouncer uniqueInstance weak
		when: ClassAdded send: #classAdded: to: self;
		when: ClassRemoved send: #classRemoved: to: self;
		when: MethodAdded send: #methodAdded: to: self;
		when: MCVersionLoaderStopped send: #versionsLoaded: to: self
]

{ #category : 'event handling' }
MCPUnloadedCode class >> versionsLoaded: anAnnouncement [
	"Every load of Monticello ends here, also those of Metacello and Iceberg, and those that failed. When a package has changes that the load would lose, whoever runs it can refuse it. The changes are then still there, and what they removed is not what the image could not load."

	| versions |
	versions := anAnnouncement versionLoader versions.
	(versions anySatisfy: [ :each | each package workingCopy modified ]) ifFalse: [ self new recordLoadOf: versions ]
]

{ #category : 'private - files' }
MCPUnloadedCode >> absentPackages [
	"Those the repository registers and the image does not have, or no longer."

	^ repository workingCopy packages reject: [ :each | each isLoaded ]
]

{ #category : 'accessing' }
MCPUnloadedCode >> definitionsIn: aSnapshot [

	^ steps definitionsOf: aSnapshot
]

{ #category : 'accessing' }
MCPUnloadedCode >> definitionsOf: aPackage in: inFiles lackedBy: inImage [
	"Those of the files that the image could not load, by what each defines."

	| name records unloaded |
	name := aPackage name asString.
	fileDefinitions at: name put: inFiles.
	records := self recordsOf: name.
	unloaded := inFiles associationsSelect: [ :each |
			            (self
				             record: each key
				             among: records
				             countsIn: inFiles
				             and: inImage) or: [ (inImage includesKey: each key) not and: [ (self missingNamesFor: each value) isNotEmpty ] ] ].
	self record: unloaded of: name heldAs: inImage.
	^ unloaded
]

{ #category : 'private - files' }
MCPUnloadedCode >> directoryOf: anIcePackage [

	^ (steps sourceDirectoryAtHeadOf: repository)
	  / ((steps sourceWriterClassFor: repository) directoryNameFor: anIcePackage) asString
]

{ #category : 'private - files' }
MCPUnloadedCode >> fileDefinitionOfClassNamed: aName [
	"nil when the files of no package that the image has define it. A package that the image lacks counts only for a class that the image removed: it may never have had the others."

	^ (self fileDefinitionOfClassNamed: aName among: self packages) ifNil: [
		  (self hasRemovedClassNamed: aName) ifTrue: [ self fileDefinitionOfClassNamed: aName among: self absentPackages ] ]
]

{ #category : 'private - files' }
MCPUnloadedCode >> fileDefinitionOfClassNamed: aName among: somePackages [

	somePackages do: [ :each |
			((fileDefinitions includesKey: each name asString) or: [ self filesOf: each mayDefineClassNamed: aName ]) ifTrue: [
				(self fileDefinitionsOf: each) at: { aName asSymbol } ifPresent: [ :definition | ^ definition ] ] ].
	^ nil
]

{ #category : 'private - files' }
MCPUnloadedCode >> fileDefinitionsOf: anIcePackage [
	"A sparse checkout can have some of the files only: the package is then read as HEAD holds it."

	^ fileDefinitions at: anIcePackage name asString ifAbsentPut: [
			  steps definitionsOf: ((self isLeftOut: anIcePackage)
					   ifTrue: [ steps snapshotOf: anIcePackage at: repository headCommit ]
					   ifFalse: [ self snapshotInFilesOf: anIcePackage ]) ]
]

{ #category : 'private - files' }
MCPUnloadedCode >> filesOf: anIcePackage mayDefineClassNamed: aName [
	"A Tonel class is a file, and a FileTree one a directory."

	| directory |
	directory := self directoryOf: anIcePackage.
	^ #( '.class.st' '.trait.st' '.class' '.trait' ) anySatisfy: [ :each |
			  | file |
			  file := directory / (aName , each).
			  file exists or: [ self isPathLeftOut: (steps pathFromRoot: file in: repository) ] ]
]

{ #category : 'private - testing' }
MCPUnloadedCode >> hasClassNamed: aName [

	^ self class environment includesKey: aName asSymbol
]

{ #category : 'private - testing' }
MCPUnloadedCode >> hasGitCheckout [
	"In a linked worktree, .git is a file."

	^ repository mcpHasCheckout and: [ (repository location asFileReference / '.git') exists ]
]

{ #category : 'private - testing' }
MCPUnloadedCode >> hasLoaded: aDefinition [
	"Whether nothing kept the image from loading it. Another package can hold it, and the image can give it otherwise than the files do."

	aDefinition isClassDefinition ifTrue: [
		^ (self hasClassNamed: aDefinition className) and: [ (self lackedNamesRequiredBy: aDefinition) isEmpty ] ].
	aDefinition isMethodDefinition ifFalse: [ ^ true ].
	^ self class environment
		  at: aDefinition className asSymbol
		  ifPresent: [ :class |
				  (aDefinition classIsMeta
					   ifTrue: [ class classSide ]
					   ifFalse: [ class instanceSide ]) includesSelector: aDefinition selector ]
		  ifAbsent: [ false ]
]

{ #category : 'private - testing' }
MCPUnloadedCode >> hasRemovedClassNamed: aName [

	^ (self class removedNames at: repository ifAbsent: [ ^ false ]) includes: aName asSymbol
]

{ #category : 'initialization' }
MCPUnloadedCode >> initialize [

	super initialize.
	steps := MCPTakeHeadCommand new.
	fileDefinitions := Dictionary new.
	missingNames := Dictionary new
]

{ #category : 'initialization' }
MCPUnloadedCode >> initializeRepository: aRepository [

	repository := aRepository.
	steps := MCPTakeHeadCommand repository: aRepository
]

{ #category : 'private - files' }
MCPUnloadedCode >> isLeftOut: anIcePackage [

	^ self isPathLeftOut: (steps pathFromRoot: (self directoryOf: anIcePackage) in: repository)
]

{ #category : 'private - files' }
MCPUnloadedCode >> isPathLeftOut: aPath [
	"Whether a sparse checkout left out the file, or some file of the directory."

	^ self leftOutPaths includes: aPath
]

{ #category : 'private - requirements' }
MCPUnloadedCode >> isRecordedClassNamed: aName [
	"Whether a class the image lacks is known never to have been loaded."

	^ self class records anySatisfy: [ :records | self class isAbsent: { aName asSymbol } in: records ]
]

{ #category : 'private - requirements' }
MCPUnloadedCode >> lackedNamesRequiredBy: aDefinition [

	^ (self requiredNamesOf: aDefinition) reject: [ :each | self hasClassNamed: each ]
]

{ #category : 'private - files' }
MCPUnloadedCode >> leftOutPaths [
	"With the directories that hold them."

	^ leftOutPaths ifNil: [
			  leftOutPaths := Set new.
			  (steps leftOutPathsOf: repository) do: [ :each |
					  | path |
					  path := each.
					  [ path isEmpty or: [ leftOutPaths includes: path ] ] whileFalse: [
							  leftOutPaths add: path.
							  path := (path includes: $/)
								          ifTrue: [ path copyUpToLast: $/ ]
								          ifFalse: [ '' ] ] ].
			  leftOutPaths ]
]

{ #category : 'testing' }
MCPUnloadedCode >> mayHoldSomeOf: anIcePackage [
	"Whether the names of the package's files are enough to say that there is something to read them for. Those that a sparse checkout left out are not there to say it."

	| directory |
	((self recordsOf: anIcePackage name asString) isNotEmpty or: [ self isLeftOut: anIcePackage ]) ifTrue: [ ^ true ].
	directory := self directoryOf: anIcePackage.
	^ directory isDirectory and: [
			  directory children anySatisfy: [ :each |
					  | parts |
					  parts := $. split: each basename.
					  parts size > 1 and: [
						  (#( 'class' 'trait' 'extension' ) includes: parts second) and: [ (self hasClassNamed: parts first) not ] ] ] ]
]

{ #category : 'accessing' }
MCPUnloadedCode >> missingNamesFor: aDefinition [
	"The classes and traits the image lacks, without which it cannot load the definition. None when it has the class, or when it removed what is missing."

	(self hasClassNamed: aDefinition className) ifTrue: [ ^ #(  ) ].
	^ (self lackedNamesRequiredBy: aDefinition) flatCollect: [ :each | self missingNamesForClassNamed: each ] as: Set
]

{ #category : 'private - requirements' }
MCPUnloadedCode >> missingNamesForClassNamed: aName [
	"The image lacks the class. When the files define it, what misses is what it needs in turn, and nothing when the image removed it. One that is recorded was never loaded, so it misses itself. Classes that need each other are read once."

	^ missingNames at: aName asSymbol ifAbsent: [
			  | names |
			  missingNames at: aName asSymbol put: #(  ).
			  names := (self fileDefinitionOfClassNamed: aName)
				           ifNil: [ { aName asString } ]
				           ifNotNil: [ :definition | self missingNamesFor: definition ].
			  (names isEmpty and: [ self isRecordedClassNamed: aName ]) ifTrue: [ names := { aName asString } ].
			  missingNames at: aName asSymbol put: names ]
]

{ #category : 'accessing' }
MCPUnloadedCode >> namesMissingFor: definitions [
	"The classes and traits the image still lacks to load the definitions, besides those they define."

	| defined |
	defined := definitions select: [ :each | each isClassDefinition ] thenCollect: [ :each | each className asString ].
	^ (definitions flatCollect: [ :each | self missingNamesFor: each ] as: Set) reject: [ :each | defined includes: each asString ]
]

{ #category : 'private - files' }
MCPUnloadedCode >> packages [

	^ packages ifNil: [ packages := steps loadedPackagesAtHeadOf: repository ]
]

{ #category : 'private - testing' }
MCPUnloadedCode >> record: aKey among: records countsIn: inFiles and: inImage [
	"The methods of a class recorded with it count only while it does: once the image has a class of that name, they are not what it lacks."

	| classKey record |
	record := records at: aKey ifAbsent: [ ^ false ].
	((record first includes: (inFiles at: aKey ifAbsent: [ nil ])) and: [ (inImage at: aKey ifAbsent: [ nil ]) = record last ])
		ifFalse: [ ^ false ].
	classKey := { aKey first }.
	^ aKey = classKey or: [
			  (records includesKey: classKey) not or: [
					  self
						  record: classKey
						  among: records
						  countsIn: inFiles
						  and: inImage ] ]
]

{ #category : 'private - records' }
MCPUnloadedCode >> record: definitions of: aPackageName heldAs: inImage [
	"Add the definitions to what is known of the package. Another checkout can define the same code otherwise, so what it defines stays. What the image holds otherwise than when it was recorded has changed since, and goes."

	| records |
	records := (self recordsOf: aPackageName) associationsSelect: [ :each |
		           (inImage at: each key ifAbsent: [ nil ]) = each value last ].
	definitions keysAndValuesDo: [ :key :definition |
			| known |
			known := records at: key ifPresent: [ :record | record first ] ifAbsent: [ #(  ) ].
			(known includes: definition) ifFalse: [
					records at: key put: {
							(known copyWith: definition).
							(inImage at: key ifAbsent: [ nil ]) } ] ].
	records
		ifEmpty: [ self class records removeKey: aPackageName ifAbsent: [ ] ]
		ifNotEmpty: [ self class records at: aPackageName put: records ]
]

{ #category : 'recording' }
MCPUnloadedCode >> recordLoadOf: versions [
	"A load of the versions just ended, or failed: record what they define and the image does not have."

	versions do: [ :each | self recordLoadOf: each snapshot into: each package ]
]

{ #category : 'recording' }
MCPUnloadedCode >> recordLoadOf: aSnapshot into: aPackage [
	"The package is one of Iceberg or of Monticello. A class it has stays as it was when the superclass or a trait of the new definition is missing. A method that the snapshot gives to a class which the image removed went with that class."

	| inImage lacked name |
	name := aPackage name asString.
	lacked := (steps definitionsOf: aSnapshot) reject: [ :each |
		          (self hasLoaded: each) or: [ each isMethodDefinition and: [ self hasRemovedClassNamed: each className ] ] ].
	(lacked isEmpty and: [ (self recordsOf: name) isEmpty ]) ifTrue: [ ^ self ].
	inImage := steps definitionsOf: (steps snapshotOf: aPackage namedAs: aSnapshot).
	self
		record: (lacked associationsSelect: [ :each | (inImage at: each key ifAbsent: [ nil ]) ~= each value ])
		of: name
		heldAs: inImage
]

{ #category : 'recording' }
MCPUnloadedCode >> recordLoadOfTree: aTree [
	"Iceberg just loaded the changes of the tree, or failed to. It loads those of the packages that the image has."

	| collector |
	aTree accept: (collector := MCPTreeDefinitionCollector new).
	repository workingCopy loadedPackages do: [ :each |
		collector snapshots at: each name asString ifPresent: [ :snapshot | self recordLoadOf: snapshot into: each ] ]
]

{ #category : 'recording' }
MCPUnloadedCode >> recordWhatTheImageLacks [
	"The files define it, and the image still lacks what it needs. Asked when a repository gets packages: the image can have loaded them before I listened, and can get what is missing before anything else looks at the files. A registration can have no checkout, or a location that Git does not know."

	self hasGitCheckout ifFalse: [ ^ self ].
	(self packages select: [ :each | self mayHoldSomeOf: each ]) do: [ :each |
			| inFiles |
			inFiles := self fileDefinitionsOf: each.
			self
				definitionsOf: each
				in: inFiles
				lackedBy: (steps definitionsOf: (steps snapshotOf: each namedAs: (MCSnapshot fromDefinitions: inFiles values))) ]
]

{ #category : 'private - records' }
MCPUnloadedCode >> recordsOf: aPackageName [

	^ self class records at: aPackageName ifAbsent: [ Dictionary new ]
]

{ #category : 'private - requirements' }
MCPUnloadedCode >> requiredNamesOf: aDefinition [
	"A class also needs its traits and the classes of its slots, which Monticello leaves out."

	aDefinition isClassDefinition ifFalse: [ ^ aDefinition requirements ].
	^ aDefinition requirements , (self traitNamesIn: aDefinition traitCompositionString)
	  , (self traitNamesIn: aDefinition classTraitCompositionString) , (self slotClassNamesOf: aDefinition)
]

{ #category : 'private - requirements' }
MCPUnloadedCode >> slotClassNamesOf: aClassDefinition [
	"A slot that is more than a name is defined by code, such as #width => ObservableSlot. Read as such, so that a symbol in it is not taken for a class."

	| definitions |
	definitions := aClassDefinition variables
		               select: [ :each | each name asString includesSubstring: '=>' ]
		               thenCollect: [ :each | each name asString ].
	^ definitions flatCollect: [ :each |
			  (OCParser parseExpression: each onError: [ :message :position | nil ]) ifNil: [ #(  ) ] ifNotNil: [ :node |
					  node allChildren
						  select: [ :child | child isVariable and: [ child name first isUppercase ] ]
						  thenCollect: [ :child | child name asString ] ] ]
]

{ #category : 'private - files' }
MCPUnloadedCode >> snapshotInFilesOf: anIcePackage [

	| directory writerClass |
	directory := steps sourceDirectoryAtHeadOf: repository.
	writerClass := steps sourceWriterClassFor: repository.
	^ [
		  steps withoutLeavingFiletreeMarkerIn: directory do: [
				  (steps
					   versionIn: (steps sourceRepositoryFor: repository writer: writerClass at: directory)
					   for: anIcePackage
					   writer: writerClass) ifNil: [ MCSnapshot empty ] ifNotNil: [ :version | version snapshot ] ] ]
		  on: Error
		  do: [ MCSnapshot empty ]
]

{ #category : 'private - requirements' }
MCPUnloadedCode >> traitNamesIn: aCompositionString [
	"The names that begin with an uppercase letter: the others are selectors."

	aCompositionString ifNil: [ ^ #(  ) ].
	^ (aCompositionString splitOn: [ :each | (each isAlphaNumeric or: [ each = $_ ]) not ]) select: [ :each |
		  each isNotEmpty and: [ each first isUppercase ] ]
]
