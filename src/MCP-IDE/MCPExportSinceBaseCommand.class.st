"
Exports to a checkout that holds the commit the image was built from, and most often newer ones: an image of Pharo and a checkout of Pharo. The image cannot reload such packages as those of a project, so it stays older than the files, and writing its packages whole would undo what others changed since.

I compare each package with that commit, the base, and write only what the image changed. An MCPPackageMerge says what that is, definition by definition. Only the files that hold it change, also in a sparse checkout, which lacks the directories of most packages.

I refuse before anything is written in two cases. The files changed the same definition as the image: repository_head_adopt then has the image's written. The clone lacks the base, as a shallow clone does: git has to fetch it.

	export := MCPExportRepositoryCommand repository: aRepository.
	export differingPackageNames
"
Class {
	#name : 'MCPExportSinceBaseCommand',
	#superclass : 'MCPExportRepositoryCommand',
	#instVars : [
		'merges',
		'head'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'executing' }
MCPExportSinceBaseCommand >> acceptFiles [
	"The caller adopted HEAD: what the image changed is to be written from now on, whatever the files hold of it. The rest of what the files hold otherwise is still theirs. In a clone that lacks the base, nothing tells one from the other, and exports go on refusing."

	| accepted |
	self lacksBase ifTrue: [ ^ self ].
	accepted := Dictionary new.
	(self exportedSnapshotsOf: repository) keysAndValuesDo: [ :name :snapshot |
			accepted at: name put: ((self packageOrganizer hasPackage: name)
					 ifTrue: [ (MCPackage named: name) snapshot ]
					 ifFalse: [ snapshot ]) ].
	self merges do: [ :each | accepted at: each key name asString put: (MCSnapshot fromDefinitions: each value acceptedDefinitions) ].
	self keepExportedSnapshots: accepted of: repository
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> baseCommit [

	^ repository lookupCommit: (self baseCommitIdOf: repository)
]

{ #category : 'private - signaling' }
MCPExportSinceBaseCommand >> baseMissingMessage [
	"Iceberg reads a commit only when the clone has its parents too."

	| commitId |
	commitId := self baseCommitIdOf: repository.
	^ String streamContents: [ :stream |
			  stream << 'The image was built from commit ' << commitId
			  <<
			  ', which this clone lacks. Without it, what the image changed cannot be told from what others changed since, and an export would undo that, so it refuses. Bring it from the remote that has it: git fetch '
			  << (self isShallow
					   ifTrue: [ '--depth 2 ' ]
					   ifFalse: [ '' ]) << 'origin ' << commitId << '.' ]
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> differingPackageNames [

	^ self lacksBase
		  ifTrue: [ super differingPackageNames ]
		  ifFalse: [ self sortedStringsFrom: (self merges collect: [ :each | each key name ]) ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> filesOf: anIcePackage [

	| directory |
	directory := (self directoriesOf: { anIcePackage } in: repository) first.
	^ self
		  bytesByPathOf: (directory isDirectory
				   ifTrue: [ directory allFiles ]
				   ifFalse: [ #(  ) ])
		  in: repository
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> headWarnings [

	self lacksBase ifTrue: [ ^ { self baseMissingMessage } ].
	^ self overwrittenNames ifEmpty: [ #(  ) ] ifNotEmpty: [ :names | { (self overwrittenMessageFor: names) } ]
]

{ #category : 'initialization' }
MCPExportSinceBaseCommand >> initializeRepository: aRepository [

	super initializeRepository: aRepository.
	head := MCPTakeHeadCommand repository: aRepository
]

{ #category : 'testing' }
MCPExportSinceBaseCommand >> isShallow [

	| gitResult |
	gitResult := self runGitArguments: #( 'rev-parse' '--is-shallow-repository' ) in: repository.
	^ (gitResult at: #status) = 0 and: [ (gitResult at: #output) trimBoth = 'true' ]
]

{ #category : 'testing' }
MCPExportSinceBaseCommand >> lacksBase [

	^ self baseCommit isUnknownCommit
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> mergeOf: anIcePackage with: aVersionOrNil [
	"The version is what the files hold, nil when they hold nothing of the package."

	| exported files |
	files := aVersionOrNil ifNil: [ self snapshotOfMissingPackage: anIcePackage ] ifNotNil: [ aVersionOrNil snapshot ].
	exported := self exportedSnapshotsOf: repository.
	^ MCPPackageMerge
		  image: (head definitionsOf: (MCPackage named: anIcePackage name) snapshot)
		  base: (head definitionsOf: (head snapshotOf: anIcePackage at: self baseCommit))
		  files: (head definitionsOf: files)
		  known: (exported at: anIcePackage name asString ifPresent: [ :snapshot | head definitionsOf: snapshot ] ifAbsent: [ nil ])
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> merges [
	"Each package the image changed, with its merge."

	^ merges ifNil: [ merges := self readMerges ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> newDirectoryPaths [
	"In a sparse checkout, git names the files of a directory it left out one by one."

	| addedPackages |
	addedPackages := self merges select: [ :each | each value fileDefinitions isEmpty ] thenCollect: [ :each | each key ].
	^ (self existingDirectoryPathsOf: addedPackages in: repository) reject: [ :each | directoriesBefore includes: each ]
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> note [

	^ (self commit: self baseCommit equals: repository headCommit)
		  ifTrue: [ '' ]
		  ifFalse: [
				  String streamContents: [ :stream |
						  stream << 'The image was built from commit ' << self shortBaseId
						  << ', not HEAD, so only what it changed since is exported: the files keep everything else.' ] ]
]

{ #category : 'private - signaling' }
MCPExportSinceBaseCommand >> overwrittenMessageFor: names [

	^ String streamContents: [ :stream |
			  | named |
			  named := names first: (5 min: names size).
			  stream << 'The image and the files both changed ' << (', ' join: named).
			  names size > named size ifTrue: [ stream << ' and ' << (names size - named size) printString << ' more' ].
			  stream << ' since commit ' << self shortBaseId
			  <<
			  ', which the image was built from. An export would undo what the files changed, so it refuses. Compile in the image what both should hold, then repository_head_adopt, after which the image''s is written.' ]
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> overwrittenNames [
	"What the image and the files both changed: a class, or a method as Class>>selector."

	^ self sortedStringsFrom: (self merges flatCollect: [ :each |
				   | keys merge |
				   merge := each value.
				   keys := merge overwrittenKeys , (self undoneKeysOf: each key in: merge).
				   self namesOfDefinitions: (keys collect: [ :key | merge definitionAt: key ] as: Array) ])
]

{ #category : 'private - merging' }
MCPExportSinceBaseCommand >> packagesToCompare [
	"Iceberg marks each package that differs from the commit the image refers to. What the image changed in one without a mark, that commit holds already, but the files can still hold what the image exported and then took back."

	| exported |
	exported := self exportedSnapshotsOf: repository.
	^ repository workingCopy loadedPackages select: [ :each | each isDirty or: [ exported includesKey: each name asString ] ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> packagesToWrite [

	^ self merges collect: [ :each | each key ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> readMerges [

	| directory |
	directory := self sourceDirectoryAtHeadOf: repository.
	^ self withoutLeavingFiletreeMarkerIn: directory do: [
			  | sourceRepository writerClass |
			  writerClass := self sourceWriterClassFor: repository.
			  sourceRepository := self sourceRepositoryFor: repository writer: writerClass at: directory.
			  self packagesToCompare asArray
				  collect: [ :each | each -> (self mergeOf: each with: (self versionIn: sourceRepository for: each writer: writerClass)) ]
				  thenReject: [ :each | each value isEmpty ] ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> restore: aPath from: filesByPath [

	| file |
	file := repository location asFileReference resolveString: aPath.
	filesByPath
		at: aPath
		ifPresent: [ :bytes |
				file parent ensureCreateDirectory.
				self write: bytes to: file ]
		ifAbsent: [ file ensureDelete ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> restoreAll: filesByPath of: anIcePackage [

	((self filesOf: anIcePackage) keys asSet
		 addAll: filesByPath keys;
		 yourself) do: [ :path | self restore: path from: filesByPath ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> shortBaseId [

	^ (self baseCommitIdOf: repository) first: 10
]

{ #category : 'private - signaling' }
MCPExportSinceBaseCommand >> signalBaseMissing [

	MCPCommandError signalErrorCode: #RepositoryBaseCommitMissing message: self baseMissingMessage details: {
			(#repository -> repository name).
			(#baseCommit -> (self baseCommitIdOf: repository)) } asDictionary
]

{ #category : 'private - signaling' }
MCPExportSinceBaseCommand >> signalOverwrittenNames: names [

	MCPCommandError signalErrorCode: #RepositoryChangedOnBothSides message: (self overwrittenMessageFor: names) details: {
			(#repository -> repository name).
			(#baseCommit -> (self baseCommitIdOf: repository)).
			(#names -> names asArray) } asDictionary
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> snapshotOfMissingPackage: anIcePackage [
	"A sparse checkout leaves out the directories of packages that HEAD holds."

	^ (self isSparse: repository)
		  ifTrue: [ head snapshotOf: anIcePackage at: repository headCommit ]
		  ifFalse: [ MCSnapshot empty ]
]

{ #category : 'executing' }
MCPExportSinceBaseCommand >> takeHead [
	"HEAD is not taken: the image goes on from its base, and the files keep what HEAD changed."

	self lacksBase ifTrue: [ ^ self signalBaseMissing ].
	self overwrittenNames ifNotEmpty: [ :names | self signalOverwrittenNames: names ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> undoneKeysOf: anIcePackage in: aMerge [
	"What the image exported and a commit undid since."

	aMerge restoredKeys ifEmpty: [ ^ #(  ) ].
	^ head
		  keys: aMerge restoredKeys
		  ofPackage: anIcePackage
		  inFiles: aMerge fileDefinitions
		  thatHeadChangedFrom: {
				  aMerge imageDefinitions.
				  aMerge knownDefinitions }
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> unloadedPackageNames [
	"An image older than the checkout lacks the packages added since, and one of Pharo never had some of them. That is nothing to repair."

	^ #(  )
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> write: aMerge of: anIcePackage through: aWriterClass [
	"The writers write a package whole, in their own way, which is not always the way of its files. Write first what the files hold, then the merge: a file that comes out alike both times is one the image did not change, and gets back the bytes it had. So does every file when a writer fails."

	| after before unchanged |
	before := self filesOf: anIcePackage.
	[
		unchanged := aMerge fileDefinitions ifEmpty: [ Dictionary new ] ifNotEmpty: [ :definitions |
				             self writeDefinitions: definitions values of: anIcePackage through: aWriterClass.
				             self filesOf: anIcePackage ].
		self writeDefinitions: aMerge mergedDefinitions of: anIcePackage through: aWriterClass ] ifCurtailed: [
		self restoreAll: before of: anIcePackage ].
	after := self filesOf: anIcePackage.
	(before keys asSet
		 addAll: after keys;
		 yourself) do: [ :path |
		(after at: path ifAbsent: [ nil ]) = (unchanged at: path ifAbsent: [ nil ]) ifTrue: [ self restore: path from: before ] ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> writeDefinitions: definitions of: anIcePackage through: aWriterClass [
	"The writers take the package's name from its organization."

	| organization |
	organization := (MCPackage named: anIcePackage name) snapshot definitions select: [ :each | each isOrganizationDefinition ].
	self
		exportSnapshot: (MCSnapshot fromDefinitions: organization asArray , definitions asArray)
		of: anIcePackage
		in: repository
		through: aWriterClass
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> writePackages [
	"The project's own files say what the commit the image refers to does, so they are written only when that is HEAD."

	| exported writerClass |
	writerClass := self sourceWriterClassFor: repository.
	(self referenceCommitLagsHeadIn: repository) ifFalse: [
			self exportProjectFileFor: repository.
			self exportPropertiesFileFor: repository ].
	exported := (self exportedSnapshotsOf: repository) copy.
	self merges do: [ :each |
			self write: each value of: each key through: writerClass.
			exported at: each key name asString put: (MCPackage named: each key name) snapshot ].
	self keepExportedSnapshots: exported of: repository
]
