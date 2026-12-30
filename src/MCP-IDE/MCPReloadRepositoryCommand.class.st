"
Loads the packages the image has of a repository from the checkout's files, over what the image holds of them, and has the image refer to HEAD. repository_reload runs it.

A package that has no files on disk stops it before anything is loaded, unless git left them out: a sparse checkout has only the directories it was asked for. I leave such a package as the image has it. One that has only some of its files on disk is left alone too, as loading it would remove the classes of the others.

A package left alone can be older than HEAD. The commit the image referred to then becomes the base of the image, so that an export writes what the image changed since, and does not undo what HEAD changed: see MCPExportSinceBaseCommand.

	reload := MCPReloadRepositoryCommand repository: aRepository.
	reload execute.
	reload leftOutPackageNames
"
Class {
	#name : 'MCPReloadRepositoryCommand',
	#superclass : 'MCPRepositoryWorkingCopyCommand',
	#instVars : [
		'repository',
		'packages',
		'leftOutPackages',
		'removedDefinitions'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPReloadRepositoryCommand class >> repository: aRepository [

	^ self new initializeRepository: aRepository
]

{ #category : 'executing' }
MCPReloadRepositoryCommand >> execute [

	| directory writerClass |
	directory := self sourceDirectoryAtHeadOf: repository.
	writerClass := self sourceWriterClassFor: repository.
	self
		withoutLeavingFiletreeMarkerIn: directory
		do: [ self loadFrom: (self sourceRepositoryFor: repository writer: writerClass at: directory) writer: writerClass ]
]

{ #category : 'initialization' }
MCPReloadRepositoryCommand >> initializeRepository: aRepository [

	repository := aRepository.
	packages := #(  ).
	leftOutPackages := #(  ).
	removedDefinitions := #(  )
]

{ #category : 'private - loading' }
MCPReloadRepositoryCommand >> leftOutAmong: somePackages in: aDirectory writer: aWriterClass [
	"The packages with a file that a sparse checkout left out and that is not on disk. Without one commit that the image refers to, nothing says what the image has changed in them, so there are none."

	| absentPaths reference root |
	reference := self referenceCommitFor: repository.
	(reference isCollection or: [ MCPIcebergCommitInfo isNoCommit: reference ]) ifTrue: [ ^ #(  ) ].
	root := repository location asFileReference.
	absentPaths := (self leftOutPathsOf: repository) reject: [ :each | (root resolveString: each) exists ].
	absentPaths ifEmpty: [ ^ #(  ) ].
	^ somePackages select: [ :each |
			  | prefix |
			  prefix := (self pathFromRoot: aDirectory / (aWriterClass directoryNameFor: each) asString in: repository) , '/'.
			  absentPaths anySatisfy: [ :path | path beginsWith: prefix ] ]
]

{ #category : 'accessing' }
MCPReloadRepositoryCommand >> leftOutPackageNames [
	"The packages left as the image has them, because a sparse checkout leaves out files of theirs."

	^ self namesOf: leftOutPackages
]

{ #category : 'private - loading' }
MCPReloadRepositoryCommand >> loadFrom: sourceRepository writer: aWriterClass [
	"The packages with no files on disk that git did not leave out are refused before anything is loaded. What the image cannot load of the others is recorded, so that an export keeps it in the files, also when that stops the load."

	| all missing versions |
	all := self loadedPackagesAtHeadOf: repository.
	leftOutPackages := self leftOutAmong: all in: sourceRepository directory writer: aWriterClass.
	packages := all reject: [ :each | leftOutPackages includes: each ].
	versions := packages collect: [ :each | each -> (self versionIn: sourceRepository for: each writer: aWriterClass) ].
	missing := versions select: [ :each | each value isNil ] thenCollect: [ :each | each key name ].
	missing ifNotEmpty: [ self signalMissingSourceForPackageNames: missing in: repository writer: aWriterClass ].
	versions := versions collect: [ :each | each value ].
	removedDefinitions := [ self loadVersionsReplacingImageChanges: versions ] ensure: [
		                      (MCPUnloadedCode in: repository) recordLoadOf: versions ].
	self takeHead
]

{ #category : 'accessing' }
MCPReloadRepositoryCommand >> loadedPackageNames [

	^ self namesOf: packages
]

{ #category : 'private' }
MCPReloadRepositoryCommand >> namesOf: somePackages [

	^ self sortedStringsFrom: (somePackages collect: [ :each | each name ])
]

{ #category : 'accessing' }
MCPReloadRepositoryCommand >> removedNames [
	"What the image held of the packages loaded and their files do not define: a class, or a method as Class>>selector."

	^ self namesOfDefinitions: removedDefinitions
]

{ #category : 'private - iceberg state' }
MCPReloadRepositoryCommand >> takeHead [

	leftOutPackages ifNotEmpty: [ ^ self takeHeadBesideLeftOutPackages ].
	self
		takeAsBase: repository headCommit of: repository;
		adoptHeadCommit: repository headCommit for: repository;
		keepWhatTheFilesHoldOf: repository
]

{ #category : 'private - iceberg state' }
MCPReloadRepositoryCommand >> takeHeadBesideLeftOutPackages [
	"The packages left alone hold what the image changed since the commit it referred to, and nothing of what HEAD changed since. That commit is kept as the base, which tells the two apart. The files of the packages loaded hold what the image now does."

	| exported known |
	exported := self exportedSnapshotsOf: repository.
	known := Dictionary new.
	self leftOutPackageNames do: [ :each | exported at: each ifPresent: [ :snapshot | known at: each put: snapshot ] ].
	(self baseCommitIdOf: repository) ifNil: [
		self keepBaseCommitId: (self commitIdFrom: (self referenceCommitFor: repository)) of: repository ].
	self
		tellOtherRepositoriesOf: repository thatPackages: packages cameFrom: repository headCommit;
		adoptHeadCommit: repository headCommit for: repository.
	packages do: [ :each | known at: each name asString put: (MCPackage named: each name) snapshot ].
	self keepExportedSnapshots: known of: repository
]
