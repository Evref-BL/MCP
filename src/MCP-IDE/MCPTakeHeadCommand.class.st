"
Makes HEAD the commit the image refers to, when git moved it there and the image lacks nothing of what it changed; refuses otherwise. What writes the image's packages over the checkout, or takes the image back to a commit, runs it first.

A commit made with git after an export holds what the image exported, so the image goes on from there and there is nothing to say. A pull, or an image that restarted from an older save, leaves in the files definitions the image does not hold, and writing its packages would undo them. The two are told apart definition by definition. The image lacks one that the files hold otherwise than it does, and otherwise than it last knew them to: as it last exported them, or as the commit it refers to holds them. A definition that only the image changed is not lacked, since the files still hold what the image knew.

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
MCPTakeHeadCommand >> definitionsOf: aSnapshot [
	"By what each defines. The list of a package's tags is left out: it follows from its classes."

	| definitions |
	definitions := Dictionary new.
	aSnapshot definitions do: [ :each | each isOrganizationDefinition ifFalse: [ definitions at: each description put: each ] ].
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

{ #category : 'accessing' }
MCPTakeHeadCommand >> lackedNames [
	"What HEAD changed and the image lacks, by name: a class, or a method as Class>>selector. A package whose files cannot be read is named itself, since nothing shows that the image lacks none of it."

	^ lackedNames ifNil: [ lackedNames := self readLackedNames ]
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> lackedNamesOf: anIcePackage in: aVersion [
	"The version is what the files hold, nil when they hold nothing of the package. HEAD holds a package the repository does not register yet, so files that hold nothing of it were not found where HEAD keeps them, and it is named itself."

	| held inFiles inImage known |
	(aVersion isNil and: [ (self registers: anIcePackage) not ]) ifTrue: [ ^ { anIcePackage name asString } ].
	inFiles := self definitionsOf: (aVersion ifNil: [ MCSnapshot empty ] ifNotNil: [ aVersion snapshot ]).
	inImage := self definitionsOf: (MCPackage named: anIcePackage name) snapshot.
	known := self definitionsOf: (self snapshotLastKnownOf: anIcePackage).
	held := (inFiles keys asSet
		         addAll: inImage keys;
		         yourself) select: [ :key |
			        | definition |
			        definition := inFiles at: key ifAbsent: [ nil ].
			        definition ~= (inImage at: key ifAbsent: [ nil ]) and: [ definition ~= (known at: key ifAbsent: [ nil ]) ] ].
	^ self namesOfDefinitions: (held collect: [ :key | inFiles at: key ifAbsent: [ inImage at: key ] ] as: Array)
]

{ #category : 'private - comparing' }
MCPTakeHeadCommand >> packagesHeadMayHaveChanged [
	"The loaded packages with a file that differs between the commit the image refers to and HEAD, and those exported since, which HEAD may have taken back. All of them when git cannot compare the two commits."

	| gitResult loadedPackages names |
	loadedPackages := repository workingCopy loadedPackages.
	(MCPIcebergCommitInfo isNoCommit: (self referenceCommitFor: repository)) ifTrue: [ ^ loadedPackages ].
	gitResult := self
		             runGitArguments: {
				             '-c'.
				             'core.quotePath=false'.
				             'diff'.
				             '--name-only'.
				             '--no-renames'.
				             (self commitIdFrom: (self referenceCommitFor: repository)).
				             'HEAD'.
				             '--' }
		             in: repository.
	(gitResult at: #status) = 0 ifFalse: [ ^ loadedPackages ].
	names := (self
		          packageNamesForPaths: ((gitResult at: #output) lines collect: [ :each | self unquotedGitPath: each ])
		          in: repository) , (self exportedSnapshotsOf: repository) keys asArray.
	^ loadedPackages select: [ :each | names includes: each name asString ]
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
	"What the image last knew the files to hold of the package: what it exported, or what the commit it refers to holds. Of a commit the clone does not have, nothing is known."

	^ (self exportedSnapshotsOf: repository) at: anIcePackage name asString ifAbsent: [
			  [ (self referenceCommitFor: repository) snapshotFor: anIcePackage ]
				  on: Error
				  do: [ MCSnapshot empty ] ]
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
