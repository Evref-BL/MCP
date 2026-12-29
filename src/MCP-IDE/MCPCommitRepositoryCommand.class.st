"
Commits a registered repository, for repository_commit. It writes the repository's packages as an export does, stages and commits every change git sees in the checkout, and adopts the new commit as the working copy's reference.

The commit also takes files the image did not write. When they hold a package the repository does not register yet, and the image has it otherwise, the commit is made but not adopted: the image then refers to an older commit than HEAD, and the next call that would undo those files refuses.

After execute, it answers the commit, the branch HEAD is on, the first line of the commit's message, the registered packages and other files the commit holds, what the files keep because the image could not load it, whether the repository registers no package, the registered packages the image lacks, and what to say of a commit it did not adopt.

"
Class {
	#name : 'MCPCommitRepositoryCommand',
	#superclass : 'MCPRepositoryWorkingCopyCommand',
	#instVars : [
		'repository',
		'message',
		'commitId',
		'branchName',
		'subject',
		'packageNames',
		'otherFiles',
		'registersNoPackage',
		'unloadedPackageNames',
		'headWarnings',
		'export'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPCommitRepositoryCommand class >> repository: aRepository message: aString [

	^ self new initializeRepository: aRepository message: aString
]

{ #category : 'private - committing' }
MCPCommitRepositoryCommand >> adoptCommit [
	"The packages the repository registers were just written, so only one the commit adds to them can hold what the image lacks."

	headWarnings := (self loadedPackagesHeadAddsTo: repository)
		                ifEmpty: [ #(  ) ]
		                ifNotEmpty: [ (MCPTakeHeadCommand repository: repository) warnings ].
	headWarnings ifEmpty: [ self adoptHeadCommit: (repository lookupCommit: commitId) for: repository ]
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> branchName [

	^ branchName
]

{ #category : 'private - committing' }
MCPCommitRepositoryCommand >> commitChanges [
	"Stage every change git sees in the checkout and commit it with the message. In a sparse checkout, git stages what the export wrote outside its directories only when asked to."

	(self modifiedPathsFromGitStatusIn: repository) ifEmpty: [ self signalNothingToCommitIn: repository ].
	self
		runGitArguments: ((self isSparse: repository)
				 ifTrue: [ #( 'add' '--all' '--sparse' ) ]
				 ifFalse: [ #( 'add' '--all' ) ])
		in: repository
		ifFailed: [ :gitResult | self signalGitCommandFailed: gitResult action: 'add' ].
	self withMessageFileDo: [ :messageFile |
			self
				runGitArguments: (self gitCommitArgumentsFor: repository messageFile: messageFile)
				in: repository
				ifFailed: [ :gitResult | self signalGitCommandFailed: gitResult action: 'commit' ] ]
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> commitId [

	^ commitId
]

{ #category : 'private - git' }
MCPCommitRepositoryCommand >> committedPathsIn: aRepository [
	"The paths the commit at HEAD changed, from the checkout root."

	| output |
	output := (self
		           runGitArguments: #( '-c' 'core.quotePath=false' 'show' '--name-only' '--format=' 'HEAD' )
		           in: aRepository
		           ifFailed: [ :gitResult | self signalGitCommandFailed: gitResult action: 'show' ]) at: #output.
	^ self sortedStringsFrom: (output lines reject: [ :each | each isEmpty ] thenCollect: [ :each | self unquotedGitPath: each ])
]

{ #category : 'private - git' }
MCPCommitRepositoryCommand >> currentBranchNameIn: aRepository [
	"The branch HEAD is on, or an empty string when HEAD is detached."

	| gitResult |
	gitResult := self runGitArguments: #( 'symbolic-ref' '--short' '-q' 'HEAD' ) in: aRepository.
	(gitResult at: #status) = 0 ifFalse: [ ^ '' ].
	^ (gitResult at: #output) trimBoth
]

{ #category : 'executing' }
MCPCommitRepositoryCommand >> execute [

	export := MCPExportRepositoryCommand repository: repository.
	export takeHead.
	(self repositoryHasChangesToCommit: repository) ifFalse: [ self signalNothingToCommitIn: repository ].
	self writePackages.
	self commitChanges.
	self readCommit
]

{ #category : 'private - git identity' }
MCPCommitRepositoryCommand >> fallbackGitUserEmail [

	^ 'mcp@example.invalid'
]

{ #category : 'private - git identity' }
MCPCommitRepositoryCommand >> fallbackGitUserName [

	^ 'MCP'
]

{ #category : 'private - git identity' }
MCPCommitRepositoryCommand >> gitCommitArgumentsFor: aRepository messageFile: aFileReference [

	| arguments |
	arguments := {
		             'commit'.
		             '-F'.
		             aFileReference pathString }.
	(self repositoryHasConfiguredGitIdentity: aRepository) ifTrue: [ ^ arguments ].
	^ {
		  '-c'.
		  ('user.name=' , self fallbackGitUserName).
		  '-c'.
		  ('user.email=' , self fallbackGitUserEmail) } , arguments
]

{ #category : 'private - git identity' }
MCPCommitRepositoryCommand >> gitConfigValueAt: key in: aRepository [

	| gitResult |
	gitResult := self
		             runGitArguments: {
				             'config'.
				             '--get'.
				             key }
		             in: aRepository.
	(gitResult at: #status) = 0 ifTrue: [ ^ (gitResult at: #output) trimBoth ].
	(gitResult at: #status) = 1 ifTrue: [ ^ '' ].
	self signalGitCommandFailed: gitResult action: 'config'
]

{ #category : 'private - git' }
MCPCommitRepositoryCommand >> headCommitDescriptionIn: aRepository [

	^ self trimmedGitOutputFor: #( 'log' '-1' '--format=%B' ) in: aRepository action: 'log'
]

{ #category : 'private - git' }
MCPCommitRepositoryCommand >> headCommitIdIn: aRepository [

	^ self trimmedGitOutputFor: #( 'rev-parse' 'HEAD' ) in: aRepository action: 'rev-parse'
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> headWarnings [

	^ headWarnings
]

{ #category : 'initialization' }
MCPCommitRepositoryCommand >> initializeRepository: aRepository message: aString [

	repository := aRepository.
	message := aString
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> keptNames [
	"What the files keep because the image could not load it."

	^ export keptNames
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> keptText [

	^ export keptText
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> otherFiles [

	^ otherFiles
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> packageNames [

	^ packageNames
]

{ #category : 'private - committing' }
MCPCommitRepositoryCommand >> readCommit [
	"Adopt the commit as the working copy's reference, then read where it is and what it holds: the branch HEAD is on, the first line of its message as git stored it, and the registered packages and other files it changed."

	| committedPaths |
	commitId := self headCommitIdIn: repository.
	self adoptCommit.
	branchName := self currentBranchNameIn: repository.
	subject := (self headCommitDescriptionIn: repository) lines ifEmpty: [ '' ] ifNotEmpty: [ :lines | lines first ].
	committedPaths := self committedPathsIn: repository.
	packageNames := self packageNamesForPaths: committedPaths in: repository.
	otherFiles := self pathsOutsidePackages: committedPaths in: repository
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> registersNoPackage [

	^ registersNoPackage
]

{ #category : 'private - diff' }
MCPCommitRepositoryCommand >> repositoryHasChangesToCommit: aRepository [

	(self repositoryHasNoCommit: aRepository) ifTrue: [ ^ true ].
	^ (self repositoryHasModifiedPackages: aRepository) or: [ (self modifiedPathsFromGitStatusIn: aRepository) isNotEmpty ]
]

{ #category : 'private - git identity' }
MCPCommitRepositoryCommand >> repositoryHasConfiguredGitIdentity: aRepository [

	^ (self gitConfigValueAt: 'user.name' in: aRepository) isNotEmpty and: [
		  (self gitConfigValueAt: 'user.email' in: aRepository) isNotEmpty ]
]

{ #category : 'private - diff' }
MCPCommitRepositoryCommand >> repositoryHasModifiedPackages: aRepository [

	^ aRepository modifiedPackages isNotEmpty
]

{ #category : 'private - diff' }
MCPCommitRepositoryCommand >> repositoryHasNoCommit: aRepository [

	^ MCPIcebergCommitInfo isNoCommit: aRepository headCommit
]

{ #category : 'private - signaling' }
MCPCommitRepositoryCommand >> signalNothingToCommitIn: aRepository [

	| comparison |
	comparison := MCPExportRepositoryCommand repository: aRepository.
	MCPCommandError
		signalErrorCode: #RepositoryNothingToCommit
		message: (String streamContents: [ :stream |
					 stream << 'Repository ' << aRepository name << ' has nothing to commit: ' << comparison agreementText
					 << ' and git sees no change in its checkout.' << comparison otherCodeInFilesText ])
		details: { (#repository -> aRepository name) } asDictionary
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> subject [

	^ subject
]

{ #category : 'private - git' }
MCPCommitRepositoryCommand >> trimmedGitOutputFor: arguments in: aRepository action: actionName [

	| gitResult |
	gitResult := self
		             runGitArguments: arguments
		             in: aRepository
		             ifFailed: [ :failedResult | self signalGitCommandFailed: failedResult action: actionName ].
	^ (gitResult at: #output) trimBoth
]

{ #category : 'accessing' }
MCPCommitRepositoryCommand >> unloadedPackageNames [

	^ unloadedPackageNames
]

{ #category : 'private - committing' }
MCPCommitRepositoryCommand >> withMessageFileDo: aBlock [
	"The message reaches git in a file: a command line of Windows holds no newline and only so many characters."

	| file |
	file := FileLocator temp asFileReference
	        / (String streamContents: [ :stream | stream << 'mcp-commit-message-' << UUID new asString << '.txt' ]).
	[
		file binaryWriteStreamDo: [ :stream | stream nextPutAll: message withUnixLineEndings utf8Encoded ].
		aBlock value: file ] ensure: [ file ensureDelete ]
]

{ #category : 'private - committing' }
MCPCommitRepositoryCommand >> writePackages [
	"Write the packages the image holds as an export does, keeping as they were the files the writer changed though the image did not."

	registersNoPackage := repository workingCopy packages isEmpty.
	export write.
	unloadedPackageNames := export unloadedPackageNames
]
