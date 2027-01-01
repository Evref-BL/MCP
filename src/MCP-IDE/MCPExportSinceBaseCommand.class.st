"
Exports to a checkout that holds the commit the image was built from, and most often newer ones: an image of Pharo and a checkout of Pharo. The image cannot reload such packages as those of a project, so it stays older than the files, and writing its packages whole would undo what others changed since.

I compare each package with that commit, the base, and write only what the image changed. An MCPPackageMerge says what that is, definition by definition. Only the files that hold it change. When the files alone changed a package, I leave it, and I say that they hold other code than the image.

A sparse checkout lacks the files of most packages. I read those of a package as HEAD holds them, whether the checkout has none of its files or some, and write only the ones the image changed. git does not look for a file it left out, so I have it look for each one the image removed.

I refuse before anything is written in two cases. The files changed the same definition as the image, or one side changed a class that the other removed: repository_head_adopt then has the image's written. The clone lacks the base, as a shallow clone does: git has to fetch it.

	export := MCPExportRepositoryCommand repository: aRepository.
	export differingPackageNames

"
Class {
	#name : 'MCPExportSinceBaseCommand',
	#superclass : 'MCPExportRepositoryCommand',
	#instVars : [
		'comparisons',
		'head',
		'leftOutPaths',
		'deletedLeftOutPaths',
		'packageNamesFilesHoldOtherwise'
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

{ #category : 'executing' }
MCPExportSinceBaseCommand >> acceptWhatHeadBrought [
	"The image can hold what HEAD changed since the base, when it loaded or committed that through another checkout. It then knows the files to hold it, and a change of it undoes nothing. What it exported before still counts for the rest."

	| known |
	self lacksBase ifTrue: [ ^ self ].
	known := (self exportedSnapshotsOf: repository) copy.
	(head packagesHeadChangedSince: (self baseCommitIdOf: repository)) do: [ :each |
			| merge |
			merge := self mergeOf: each with: (head snapshotOf: each at: repository headCommit).
			known at: each name asString put: (MCSnapshot fromDefinitions: merge agreedDefinitions) ].
	self keepExportedSnapshots: known of: repository
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> agreementText [

	^ self packageNamesFilesHoldOtherwise
		  ifEmpty: [ super agreementText ]
		  ifNotEmpty: [ 'its files hold all that the image changed' ]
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

{ #category : 'private' }
MCPExportSinceBaseCommand >> comparisons [
	"Each package the image may have changed, with its merge."

	^ comparisons ifNil: [ comparisons := self readComparisons ]
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> deletedPaths [
	"With the files that a sparse checkout did not have on disk either."

	^ self sortedStringsFrom: super deletedPaths , deletedLeftOutPaths
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> differingPackageNames [

	^ self lacksBase
		  ifTrue: [ super differingPackageNames ]
		  ifFalse: [ self sortedStringsFrom: (self merges collect: [ :each | each key name ]) ]
]

{ #category : 'private - sparse checkout' }
MCPExportSinceBaseCommand >> directoryHoldingAllOf: anIcePackage in: aDirectory writer: aWriterClass [
	"The source directory, or a copy in memory of what it has of the package, with the files a sparse checkout left out. Reading the package from the files on disk alone would take the others for removed."

	| copy files leftOut packageDirectory |
	packageDirectory := aDirectory / (aWriterClass directoryNameFor: anIcePackage) asString.
	leftOut := self leftOutFilesIn: packageDirectory.
	leftOut ifEmpty: [ ^ aDirectory ].
	files := OrderedCollection new.
	aDirectory isDirectory ifTrue: [ files addAll: aDirectory files ].
	packageDirectory isDirectory ifTrue: [ files addAll: packageDirectory allFiles ].
	copy := FileSystem memory root.
	(self bytesByPathOf: files in: repository) , leftOut keysAndValuesDo: [ :path :bytes |
			| file |
			file := copy resolveString: path.
			file parent ensureCreateDirectory.
			self write: bytes to: file ].
	^ copy resolveString: (self pathFromRoot: aDirectory in: repository)
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> filesHoldOtherwise: anIcePackage [
	"A package whose files cannot be read counts: nothing shows the two equal."

	^ [
		  (self
			   readFilesOf: { anIcePackage }
			   thenCollect: [ :package :snapshot |
			   (head definitionsOf: (self snapshotOf: package namedAs: snapshot)) ~= (head definitionsOf: snapshot) ]) first ]
		  on: Error
		  do: [ true ]
]

{ #category : 'private - sparse checkout' }
MCPExportSinceBaseCommand >> haveGitSeeDeletionOf: paths [
	"git does not look for a file the checkout left out, so one the image removed would stay in every commit. The index keeps its content: nothing is staged."

	paths do: [ :each |
			self
				runGitArguments: {
						'update-index'.
						'--no-skip-worktree'.
						'--'.
						each }
				in: repository
				ifFailed: [ :gitResult | self signalGitCommandFailed: gitResult action: 'update-index' ] ]
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> headWarnings [

	self lacksBase ifTrue: [ ^ { self baseMissingMessage } ].
	^ (self overwrittenNames ifEmpty: [ #(  ) ] ifNotEmpty: [ :names | { (self overwrittenMessageFor: names) } ])
	  , self warningsForClassesBelowRemovedOnes
]

{ #category : 'initialization' }
MCPExportSinceBaseCommand >> initializeRepository: aRepository [

	super initializeRepository: aRepository.
	head := MCPTakeHeadCommand repository: aRepository.
	keptDefinitions := Dictionary new.
	deletedLeftOutPaths := OrderedCollection new
]

{ #category : 'testing' }
MCPExportSinceBaseCommand >> isShallow [

	| gitResult |
	gitResult := self runGitArguments: #( 'rev-parse' '--is-shallow-repository' ) in: repository.
	^ (gitResult at: #status) = 0 and: [ (gitResult at: #output) trimBoth = 'true' ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> keptDefinitions [
	"What the image could not load is found with what it changed: the files can also hold what others added since the base, which an export leaves alone in any case."

	self lacksBase ifFalse: [ self comparisons ].
	^ keptDefinitions
]

{ #category : 'testing' }
MCPExportSinceBaseCommand >> lacksBase [

	^ self baseCommit isUnknownCommit
]

{ #category : 'private - sparse checkout' }
MCPExportSinceBaseCommand >> leftOutFilesIn: aDirectory [
	"The bytes HEAD has of each file of the directory that the checkout left out, by path."

	| files prefix root |
	prefix := (self pathFromRoot: aDirectory in: repository) , '/'.
	root := repository location asFileReference.
	files := Dictionary new.
	(self leftOutPaths select: [ :each | (each beginsWith: prefix) and: [ (root resolveString: each) exists not ] ]) ifNotEmpty: [
			:paths |
			| committed |
			committed := repository headCommit fileSystem.
			paths do: [ :each |
					| file |
					file := committed resolveString: each.
					file exists ifTrue: [ files at: each put: (self bytesOf: file) ] ] ].
	^ files
]

{ #category : 'private - sparse checkout' }
MCPExportSinceBaseCommand >> leftOutPaths [

	^ leftOutPaths ifNil: [ leftOutPaths := self leftOutPathsOf: repository ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> leftOutPathsIn: filesByPath absentFrom: others [

	^ filesByPath keys select: [ :path |
		  (self leftOutPaths includes: path) and: [ others noneSatisfy: [ :each | each includesKey: path ] ] ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> mergeOf: anIcePackage holding: imageDefinitions with: aSnapshot [

	| exported |
	exported := self exportedSnapshotsOf: repository.
	^ MCPPackageMerge
		  image: imageDefinitions
		  base: (head definitionsOf: (head snapshotOf: anIcePackage at: self baseCommit))
		  files: (head definitionsOf: aSnapshot)
		  known: (exported
				   at: anIcePackage name asString
				   ifPresent: [ :snapshot | head definitionsOf: (self snapshot: snapshot namedAs: aSnapshot) ]
				   ifAbsent: [ nil ])
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> mergeOf: anIcePackage with: aSnapshot [
	"The snapshot is what the files hold. What the image could not load would count as removed since the base, so the image takes it from the files."

	<ignoreChanelCleaners: #( ChanelEmptyConditionalSimplifierCleaner )>
	| imageDefinitions kept merge |
	imageDefinitions := head definitionsOf: (self snapshotOf: anIcePackage namedAs: aSnapshot).
	merge := self mergeOf: anIcePackage holding: imageDefinitions with: aSnapshot.
	merge isEmpty ifTrue: [ ^ merge ].
	kept := (unloadedCode definitionsOf: anIcePackage in: merge fileDefinitions lackedBy: imageDefinitions) associationsSelect: [
		        :each | merge changedKeys includes: each key ].
	kept ifEmpty: [ ^ merge ].
	keptDefinitions at: anIcePackage name asString put: kept.
	^ self
		  mergeOf: anIcePackage
		  holding: (imageDefinitions
				   addAll: kept;
				   yourself)
		  with: aSnapshot
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> merges [
	"Each package the image changed, with its merge."

	^ self comparisons reject: [ :each | each value isEmpty ]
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

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> nothingToWriteText [
	"The files can hold other code than the image all the same."

	^ 'nothing to write, its files already hold what the image changed.'
]

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> otherCodeInFilesText [

	^ self packageNamesFilesHoldOtherwise ifEmpty: [ self keptText ] ifNotEmpty: [ :names |
			  String streamContents: [ :stream |
					  stream << ' The files hold other code than the image in ' << (self textNamingFirstOf: names)
					  << ', which an export leaves as it is.' << self keptText ] ]
]

{ #category : 'private - signaling' }
MCPExportSinceBaseCommand >> overwrittenMessageFor: names [

	^ String streamContents: [ :stream |
		  stream << 'The image and the files both changed ' << (self textNamingFirstOf: names) << ' since commit ' << self shortBaseId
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

{ #category : 'accessing' }
MCPExportSinceBaseCommand >> packageNamesFilesHoldOtherwise [
	"The packages in which only the files hold changes. An export leaves them alone, though the image does not match its files."

	^ packageNamesFilesHoldOtherwise ifNil: [ packageNamesFilesHoldOtherwise := self readPackageNamesFilesHoldOtherwise ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> packagesChangedInFiles [
	"Those that git sees changed in the checkout, and those that HEAD changed since the commit Iceberg compares the image with. Nothing marks either."

	| edited |
	edited := self packagesEditedInFilesOf: repository.
	(self referenceCommitLagsHeadIn: repository) ifFalse: [ ^ edited ].
	^ edited asSet
		  addAll: (head packagesHeadChangedSince: (self commitIdFrom: (self referenceCommitFor: repository)));
		  yourself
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
MCPExportSinceBaseCommand >> readComparisons [

	^ self
		  readFilesOf: self packagesToCompare asArray
		  thenCollect: [ :package :snapshot | package -> (self mergeOf: package with: snapshot) ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> readFilesOf: packages thenCollect: aBlock [
	"aBlock takes each package and the snapshot of what the files hold of it. A package that they hold nothing of has no version there."

	| directory |
	packages ifEmpty: [ ^ #(  ) ].
	directory := self sourceDirectoryAtHeadOf: repository.
	^ self withoutLeavingFiletreeMarkerIn: directory do: [
		  | writerClass |
		  writerClass := self sourceWriterClassFor: repository.
		  packages collect: [ :each |
			  | sourceRepository version |
			  sourceRepository := self
				                      sourceRepositoryFor: repository
				                      writer: writerClass
				                      at: (self directoryHoldingAllOf: each in: directory writer: writerClass).
			  version := self versionIn: sourceRepository for: each writer: writerClass.
			  aBlock value: each value: (version ifNil: [ MCSnapshot empty ] ifNotNil: [ version snapshot ]) ] ]
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> readPackageNamesFilesHoldOtherwise [

	| compared left unmarked |
	self lacksBase ifTrue: [ ^ #(  ) ].
	compared := self comparisons collect: [ :each | each key ].
	left := self comparisons
		        select: [ :each | each value isEmpty and: [ each value filesHoldTheImage not ] ]
		        thenCollect: [ :each | each key ].
	unmarked := self packagesChangedInFiles select: [ :each | (compared includes: each) not and: [ self filesHoldOtherwise: each ] ].
	^ self sortedStringsFrom: (left , unmarked asArray collect: [ :each | each name ])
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

{ #category : 'executing' }
MCPExportSinceBaseCommand >> takeHead [
	"HEAD is not taken: the image goes on from its base, and the files keep what HEAD changed."

	self lacksBase ifTrue: [ ^ self signalBaseMissing ].
	self refuseClassesBelowRemovedOnes.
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

{ #category : 'executing' }
MCPExportSinceBaseCommand >> write [
	"A file that a sparse checkout left out has its order of methods in HEAD alone."

	| leftOut |
	leftOut := Dictionary new.
	(self directoriesOf: self packagesToWrite in: repository) do: [ :each | leftOut addAll: (self leftOutFilesIn: each) ].
	super write.
	self restoreMethodOrderIn: repository fromSnapshot: leftOut
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> write: aMerge of: anIcePackage through: aWriterClass [
	"A file that holds no change gets back the bytes it had, or goes when a sparse checkout left it out."

	| files |
	files := self
		         writeSnapshot: (self snapshotOf: anIcePackage holding: aMerge mergedDefinitions)
		         over:
		         (aMerge fileDefinitions
			          ifEmpty: [ nil ]
			          ifNotEmpty: [ :definitions | self snapshotOf: anIcePackage holding: definitions values ])
		         of: anIcePackage
		         through: aWriterClass.
	deletedLeftOutPaths addAll: (self leftOutPathsIn: files unchanged absentFrom: {
				 files before.
				 files after })
]

{ #category : 'private' }
MCPExportSinceBaseCommand >> writePackages [
	"The project's own files say what the commit the image refers to does, so they are written only when that is HEAD. A sparse checkout can lack the source directory that holds one of them."

	| exported writerClass |
	writerClass := self sourceWriterClassFor: repository.
	(self referenceCommitLagsHeadIn: repository) ifFalse: [
			self exportProjectFileFor: repository.
			(self repositorySourceDirectoryFor: repository) ensureCreateDirectory.
			self exportPropertiesFileFor: repository ].
	exported := (self exportedSnapshotsOf: repository) copy.
	self merges do: [ :each |
			self write: each value of: each key through: writerClass.
			exported at: each key name asString put: (MCPackage named: each key name) snapshot ].
	self keepExportedSnapshots: exported of: repository.
	self haveGitSeeDeletionOf: deletedLeftOutPaths
]
