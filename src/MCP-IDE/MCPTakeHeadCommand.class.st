"
Makes HEAD the commit the image refers to, when git moved it there and the image lacks nothing of what it changed; refuses otherwise. What writes the image's packages over the checkout, or takes the image back to a commit, runs it first.

A commit made with git after an export holds what the image exported, so the image goes on from there and there is nothing to say. A pull, or an image that restarted from an older save, leaves in the files definitions the image does not hold, and writing its packages would undo them. The two are told apart definition by definition. The image lacks one that the files hold otherwise than it does, and otherwise than it last knew them to: as it last exported them, or as the commit it refers to holds them. A definition that only the image changed is not lacked, since the files still hold what the image knew. Nor is one that no commit changed: git checkout or git stash took the image's export out of the files, and the next export only puts it back.

Taking HEAD also registers the packages HEAD adds. One the image already has, in an older version for example, is compared too: the next export would write it.

lackedNames answers those definitions and changes nothing.
"
Class {
	#name : 'MCPTakeHeadCommand',
	#superclass : 'MCPRepositoryWorkingCopyCommand',
	#instVars : [
		'repository',
		'lackedNames'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPTakeHeadCommand class >> repository: aRepository [

	^ self new initializeRepository: aRepository
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> commitIdsSinceReferenceOf: anIcePackage ifFailed: aBlock [
	"The commits of HEAD that the commit the image refers to does not have and that touch the package's directory, wherever it is, as either format names it. The oldest comes first: the image's own export is most often committed right away."

	| gitResult range reference |
	reference := self referenceCommitFor: repository.
	range := (MCPIcebergCommitInfo isNoCommit: reference)
		         ifTrue: [ 'HEAD' ]
		         ifFalse: [ (self commitIdFrom: reference) , '..HEAD' ].
	gitResult := self
		             runGitArguments: {
				             'rev-list'.
				             '--reverse'.
				             '--full-history'.
				             range.
				             '--'.
				             (':(top,glob)**/{1}/**' format: { anIcePackage name }).
				             (':(top,glob)**/{1}.package/**' format: { anIcePackage name }) }
		             in: repository.
	(gitResult at: #status) = 0 ifFalse: [ ^ aBlock value ].
	^ (gitResult at: #output) lines reject: [ :each | each isEmpty ]
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> definitionsOf: aSnapshot [
	"By what each defines. The list of a package's tags is left out: it follows from its classes. A comment is compared with the line ends of the image, as Monticello compares the source of a method: code can give a comment others, and the files do not keep them."

	| definitions |
	definitions := Dictionary new.
	aSnapshot definitions do: [ :each |
		each isOrganizationDefinition ifFalse: [ definitions at: each description put: (self withInternalLineEndings: each) ] ].
	^ definitions
]

{ #category : 'private - errors' }
MCPTakeHeadCommand >> describeLackedNamesOn: aStream [
	"A pull may bring hundreds: name a few, and count the others."

	| named |
	named := self lackedNames first: (5 min: self lackedNames size).
	aStream << 'HEAD changed ' << (', ' join: named).
	self lackedNames size > named size ifTrue: [ aStream << ' and ' << (self lackedNames size - named size) printString << ' more' ].
	aStream << ', which the image lacks'
]

{ #category : 'private - errors' }
MCPTakeHeadCommand >> describeRemediesOn: aStream [

	aStream
	<<
	'repository_reload loads the files and drops what only the image holds. To keep both, compile what it lacks from the files. To keep only the image''s, repository_head_adopt.'
]

{ #category : 'executing' }
MCPTakeHeadCommand >> execute [

	(self referenceCommitLagsHeadIn: repository) ifFalse: [ ^ self ].
	self lackedNames ifNotEmpty: [ self signalImageLacksChanges ].
	self adoptHeadCommit: repository headCommit for: repository
]

{ #category : 'initialization' }
MCPTakeHeadCommand >> initializeRepository: aRepository [

	repository := aRepository
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> keys: keys of: definitions otherwiseThanIn: others [
	"Those the definitions hold otherwise than each of the others does. Holding nothing under a key counts as a way to hold it."

	^ keys select: [ :key |
			  | definition |
			  definition := definitions at: key ifAbsent: [ nil ].
			  others noneSatisfy: [ :each | (each at: key ifAbsent: [ nil ]) = definition ] ]
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> keys: keys ofPackage: anIcePackage committedAs: exported [
	"Those that a commit made since the one the image refers to holds as the image exported them. All of them when git cannot list these commits."

	| committed |
	committed := Set new.
	(self commitIdsSinceReferenceOf: anIcePackage ifFailed: [ ^ keys ]) do: [ :id |
			| definitions |
			definitions := self definitionsOf: (self snapshotOf: anIcePackage at: (repository lookupCommit: id)).
			committed addAll: (keys copyWithoutAll: (self keys: keys of: definitions otherwiseThanIn: { exported })).
			committed size = keys size ifTrue: [ ^ keys ] ].
	^ committed
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> keys: keys ofPackage: anIcePackage inFiles: inFiles thatHeadChangedFrom: hadByImage [
	"The files can also differ from what the image exported because the export was taken out of them, with git checkout or git stash, and that is no change of HEAD. HEAD changed what it holds otherwise than the commit the image refers to does. What both hold alike it changed only if it took back what the image exported. A package that is not found in HEAD, whose directory HEAD may have moved, is read from the files."

	| changed inHead inReference unchanged |
	inHead := (self definitionsOf: (self snapshotOf: anIcePackage at: repository headCommit)) ifEmpty: [ inFiles ].
	inReference := self definitionsOf: (self snapshotOf: anIcePackage at: (self referenceCommitFor: repository)).
	changed := self keys: keys of: inHead otherwiseThanIn: hadByImage.
	unchanged := changed copyWithoutAll: (self keys: changed of: inHead otherwiseThanIn: { inReference }).
	unchanged ifEmpty: [ ^ changed ].
	^ changed copyWithoutAll: (unchanged copyWithoutAll: (self keys: unchanged ofPackage: anIcePackage committedAs: hadByImage last))
]

{ #category : 'accessing' }
MCPTakeHeadCommand >> lackedNames [
	"What HEAD changed and the image lacks, by name: a class, or a method as Class>>selector. A package whose files cannot be read is named itself, since nothing shows that the image lacks none of it."

	^ lackedNames ifNil: [ lackedNames := self readLackedNames ]
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> lackedNamesOf: anIcePackage in: aVersion [
	"The version is what the files hold, nil when they hold nothing of the package. HEAD holds a package the repository does not register yet, so files that hold nothing of it were not found where HEAD keeps them, and it is named itself. What the image could not load is not lacked: an export leaves it in the files."

	| files hadByImage inFiles inImage keys |
	(aVersion isNil and: [ (self registers: anIcePackage) not ]) ifTrue: [ ^ { anIcePackage name asString } ].
	files := aVersion ifNil: [ MCSnapshot empty ] ifNotNil: [ aVersion snapshot ].
	inFiles := self definitionsOf: files.
	inImage := self definitionsOf: (self snapshotOf: anIcePackage namedAs: files).
	inImage addAll: ((MCPUnloadedCode in: repository) definitionsOf: anIcePackage in: inFiles lackedBy: inImage).
	hadByImage := {
		              inImage.
		              (self definitionsOf: (self snapshot: (self snapshotLastKnownOf: anIcePackage) namedAs: files)) }.
	keys := self
		        keys: (inFiles keys asSet
				         addAll: inImage keys;
				         yourself)
		        of: inFiles
		        otherwiseThanIn: hadByImage.
	keys ifEmpty: [ ^ #(  ) ].
	keys := self
		        keys: keys
		        ofPackage: anIcePackage
		        inFiles: inFiles
		        thatHeadChangedFrom: hadByImage.
	^ self namesOfDefinitions: (keys collect: [ :key | inFiles at: key ifAbsent: [ inImage at: key ] ] as: Array)
]

{ #category : 'comparing' }
MCPTakeHeadCommand >> packagesHeadChangedSince: aCommitId [
	"The loaded packages with a file that differs between the commit and HEAD. All of them when git cannot compare the two."

	| gitResult loadedPackages names |
	loadedPackages := repository workingCopy loadedPackages.
	gitResult := self
		             runGitArguments: {
				             '-c'.
				             'core.quotePath=false'.
				             'diff'.
				             '--name-only'.
				             '--no-renames'.
				             aCommitId.
				             'HEAD'.
				             '--' }
		             in: repository.
	(gitResult at: #status) = 0 ifFalse: [ ^ loadedPackages ].
	names := self
		         packageNamesForPaths: ((gitResult at: #output) lines collect: [ :each | self unquotedGitPath: each ])
		         in: repository.
	^ loadedPackages select: [ :each | names includes: each name asString ]
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> packagesHeadMayHaveChanged [
	"The loaded packages with a file that differs between the commit the image refers to and HEAD, and those exported since: HEAD may have taken what was exported and taken it back, which leaves no difference."

	| changed exportedNames loadedPackages |
	loadedPackages := repository workingCopy loadedPackages.
	(MCPIcebergCommitInfo isNoCommit: (self referenceCommitFor: repository)) ifTrue: [ ^ loadedPackages ].
	changed := self packagesHeadChangedSince: (self commitIdFrom: (self referenceCommitFor: repository)).
	exportedNames := (self exportedSnapshotsOf: repository) keys.
	^ loadedPackages select: [ :each | (changed includes: each) or: [ exportedNames includes: each name asString ] ]
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> readLackedNames [

	| directory packages |
	(self referenceCommitLagsHeadIn: repository) ifFalse: [ ^ #(  ) ].
	packages := self packagesHeadMayHaveChanged asArray , (self loadedPackagesHeadAddsTo: repository).
	packages ifEmpty: [ ^ #(  ) ].
	directory := self sourceDirectoryAtHeadOf: repository.
	^ self withoutLeavingFiletreeMarkerIn: directory do: [
			  | sourceRepository writerClass |
			  writerClass := self sourceWriterClassFor: repository.
			  sourceRepository := self sourceRepositoryFor: repository writer: writerClass at: directory.
			  self sortedStringsFrom: (packages flatCollect: [ :each |
						   [ self lackedNamesOf: each in: (self versionIn: sourceRepository for: each writer: writerClass) ]
							   on: Error
							   do: [ { each name } ] ]) ]
]

{ #category : 'testing' }
MCPTakeHeadCommand >> registers: anIcePackage [

	^ (self sortedStringsFrom: repository workingCopy packageNames) includes: anIcePackage name asString
]

{ #category : 'private - errors' }
MCPTakeHeadCommand >> signalImageLacksChanges [

	MCPCommandError
		signalErrorCode: #RepositoryReferenceBehindHead
		message: (String streamContents: [ :stream |
					 self describeLackedNamesOn: stream.
					 stream << '. This would undo it, so nothing was done. '.
					 self describeRemediesOn: stream ])
		details: {
				(#repository -> repository name).
				(#referenceCommit -> (self commitIdFrom: (self referenceCommitFor: repository))).
				(#headCommit -> (self commitIdFrom: repository headCommit)) } asDictionary
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> snapshotLastKnownOf: anIcePackage [
	"What the image last knew the files to hold of the package: what it exported, or what the commit it refers to holds."

	^ (self exportedSnapshotsOf: repository)
		  at: anIcePackage name asString
		  ifAbsent: [ self snapshotOf: anIcePackage at: (self referenceCommitFor: repository) ]
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> snapshotOf: anIcePackage at: aCommit [
	"Of a commit the clone does not have, nothing is known. A file that a partial clone left on its remote is no such case: taken as absent, it would read as a change."

	^ [ aCommit snapshotFor: anIcePackage ]
		  on: Error
		  do: [ :error |
				  (self isError: error ofAFileLeftOnTheRemoteOf: repository) ifTrue: [ error pass ].
				  MCSnapshot empty ]
]

{ #category : 'accessing' }
MCPTakeHeadCommand >> warnings [
	"What to say of HEAD to a caller that writes nothing."

	self lackedNames ifEmpty: [ ^ #(  ) ].
	^ { (String streamContents: [ :stream |
			   self describeLackedNamesOn: stream.
			   stream << '. An export would undo this, so it will refuse. '.
			   self describeRemediesOn: stream ]) }
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> withInternalLineEndings: aDefinition [
	"The snapshot is of the image, so the definition it holds stays as it is."

	| comment |
	aDefinition isClassDefinition ifFalse: [ ^ aDefinition ].
	comment := aDefinition comment ifNil: [ ^ aDefinition ].
	^ aDefinition copy
		  instVarNamed: #comment put: comment withInternalLineEndings;
		  yourself
]
