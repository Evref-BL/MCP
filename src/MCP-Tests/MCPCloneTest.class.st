"
What repository_attach does with the clones that agents make to work on a large project: one without history, one that leaves files on its remote, one of another checkout of the machine. It takes from its superclass the checkouts and the calls, and none of its tests.
"
Class {
	#name : 'MCPCloneTest',
	#superclass : 'MCPRepositoryHeadTest',
	#instVars : [
		'root'
	],
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'helpers' }
MCPCloneTest >> assertAChangeLeavesOneFileIn: aLocation [

	self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
	self assertSilentExportOf: self cloneName.
	self assert: (self uncommittedPathsIn: aLocation) equals: #( 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st' )
]

{ #category : 'helpers' }
MCPCloneTest >> assertAttached: aResult [
	"Metacello asks each registered repository whether it is a clone of a project that it loads."

	self deny: (self resultIndicatesError: aResult) description: (self summaryFrom: aResult).
	self assert: ((self dataFrom: aResult) at: #packages) asArray equals: #( 'MCPLineEnds-A' 'MCPLineEnds-B' ).
	self deny: (self cloneRepository isCloneOfUrl: 'https://github.com/pharo-project/pharo.git')
]

{ #category : 'helpers' }
MCPCloneTest >> attach: aLocation [

	^ self attachRepositoryNamed: self cloneName location: aLocation pathString packages: #(  )
]

{ #category : 'helpers' }
MCPCloneTest >> cloneName [

	^ 'mcp-clone'
]

{ #category : 'helpers' }
MCPCloneTest >> cloneRepository [

	^ IceRepository repositories detect: [ :each | each name asString = self cloneName ]
]

{ #category : 'private' }
MCPCloneTest >> deleteDirectoryIfExists: aFileReference [
	"Windows deletes no file that is open. libgit2 keeps the packs of a clone open until its repository is collected, and in Pharo 13 even after, until the image quits: they then stay in the temporary directory."

	[ super deleteDirectoryIfExists: aFileReference ]
		on: CannotDeleteFileException
		do: [
				Smalltalk garbageCollect.
				[ aFileReference ensureDeleteAll ]
					on: CannotDeleteFileException
					do: [ :stillOpen | stillOpen return ] ]
]

{ #category : 'helpers' }
MCPCloneTest >> remotePathOf: aLocation [

	^ (self cloneRepository remotes collect: [ :each | each url asZnUrl asFileReference pathString ]) first
]

{ #category : 'private' }
MCPCloneTest >> temporaryRepositoryRoot [
	"On Windows, a directory for this test alone, since what it leaves there must stop no other test."

	OSPlatform current isWindows ifFalse: [ ^ super temporaryRepositoryRoot ].
	^ root ifNil: [ root := FileLocator temp asFileReference / ('mcp-' , UUID new asString36) ]
]

{ #category : 'tests' }
MCPCloneTest >> testACloneOfAPathAttaches [
	"Git takes a path as the URL of a remote, absolute or from the checkout."

	self withTwoCommitsDo: [ :source |
			self withCloneOf: source pathString options: '' do: [ :location |
					self assertAttached: (self attach: location).
					self assert: (self remotePathOf: location) equals: source canonicalize pathString.
					self assert: self cloneRepository origin url equals: self cloneRepository remotes first url.
					self assertAChangeLeavesOneFileIn: location ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testACloneOfARelativePathAttaches [

	self withTwoCommitsDo: [ :source |
			self withCloneOf: source pathString options: '' do: [ :location |
					self git: 'remote set-url origin ../elsewhere' in: location.
					self assertAttached: (self attach: location).
					self assert: (self remotePathOf: location) equals: (location parent / 'elsewhere') canonicalize pathString ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testACloneOfAURLThatEndsInASlashAttaches [
	"Git ignores the slash."

	self withTwoCommitsDo: [ :source |
			self withCloneOf: source pathString options: '' do: [ :location |
					self git: 'remote set-url origin https://example.invalid/owner/project.git/' in: location.
					self assertAttached: (self attach: location).
					{
						self cloneRepository origin.
						self cloneRepository remotes first } do: [ :remote |
							self assert: remote owner equals: 'owner'.
							self assert: remote projectName equals: 'project' ].
					self assert: (self cloneRepository isCloneOfUrl: 'https://example.invalid/owner/project.git').
					self assertAChangeLeavesOneFileIn: location ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testACloneOfAURLWithoutPathAttachesWithoutThatRemote [

	self withTwoCommitsDo: [ :source |
			self withCloneOf: source pathString options: '' do: [ :location |
					self git: 'remote set-url origin https://example.invalid/' in: location.
					self assertAttached: (self attach: location).
					self assertEmpty: self cloneRepository remotes.
					self assert: self cloneRepository origin url equals: 'https://example.invalid/' ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testACloneOfAnUnknownURLAttachesWithoutThatRemote [
	"Git reads an alias of ssh, which Iceberg does not. The remote is no repository to fetch from, but its name is taken."

	self withTwoCommitsDo: [ :source |
			self withCloneOf: source pathString options: '' do: [ :location |
					self git: 'remote set-url origin alias:owner/project.git' in: location.
					self assertAttached: (self attach: location).
					self assertEmpty: self cloneRepository remotes.
					self assert: self cloneRepository origin url equals: 'alias:owner/project.git'.
					self assert: (self cloneRepository hasRemoteNamed: 'origin').
					self deny: (self cloneRepository hasRemoteNamed: 'upstream') ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testACloneOfAnotherPharoAttaches [
	"A class that the commit initializes can have another name in the image, which keeps the old one as an alias. Pharo 13 has its classes of the parser so. Git makes the commit, so that the image reads it first in the clone, and a second later than the one before: the package cache names a version by the second of its commit."

	self withCheckoutDo: [ :repositoryName :source |
			| class |
			class := self classNamed: 'MCPLineEndsAlpha'.
			class class compile: 'initialize' classified: 'initialization'.
			self assertSilentExportOf: repositoryName.
			(Delay forMilliseconds: 1100) wait.
			self commitAllIn: source message: 'Initialize'.
			self withCloneOf: source pathString options: '' do: [ :location |
					[
						class rename: 'MCPLineEndsRenamed'.
						class environment at: #MCPLineEndsAlpha put: class.
						self assertAttached: (self attach: location) ] ensure: [
							class environment removeKey: #MCPLineEndsAlpha ifAbsent: [ ].
							class rename: 'MCPLineEndsAlpha' ] ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testAPartialCloneAttachesOnceTheAnswerIsFollowed [

	self withTwoCommitsDo: [ :source |
			self withCloneOf: (self urlOf: source) options: self withoutFilesOption , ' --no-checkout' do: [ :location |
					| result |
					result := self attach: location.
					self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryPartialClone'.
					((self errorFrom: result) at: #commands) do: [ :each | self shellOutput: each ].
					self assertAttached: (self attach: location) ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testAReloadGoesOnWhenACloneLeftFilesOnItsRemote [
	"The clone fetched a commit without its files, so what HEAD changed in it cannot be read. It is not the checkout reloaded."

	self withCheckoutDo: [ :repositoryName :source |
			self withCloneOf: (self urlOf: source) options: '' do: [ :location |
					| result |
					self assertAttached: (self attach: location).
					MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: location) of: self cloneRepository.
					self method: 'two' answering: '23' in: source.
					self commitAllIn: source message: 'Twenty-three'.
					self git: 'config remote.origin.promisor true' in: location.
					self git: 'fetch -q ' , self withoutFilesOption , ' origin' in: location.
					self git: 'update-ref HEAD FETCH_HEAD' in: location.
					self callToolNamed: 'repository_update' withArguments: {
							(#repository -> repositoryName).
							(#removePackages -> #( 'MCPLineEnds-B' )) } asDictionary.
					result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self textFrom: result) ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testAShallowCloneAttaches [
	"Its only commit names a parent that the clone lacks."

	self withTwoCommitsDo: [ :source |
			self withCloneOf: (self urlOf: source) options: '--depth 1' do: [ :location |
					self assert: (self git: 'rev-parse --is-shallow-repository' in: location) equals: 'true'.
					self assertAttached: (self attach: location).
					self assertEmpty: self cloneRepository headCommit ancestorIds.
					self assertAChangeLeavesOneFileIn: location.
					self deny: (self resultIndicatesError: (self commitRepositoryNamed: self cloneName message: 'Eleven')).
					self assert: self cloneRepository headCommit ancestorIds size equals: 1 ] ]
]

{ #category : 'tests' }
MCPCloneTest >> testASparsePartialCloneAttachesOnceTheAnswersAreFollowed [
	"libgit2 opens no clone with a configuration for each worktree, before a version that does, and never brings a file that git left on the remote. Each refusal gives the commands that settle it."

	self withTwoCommitsDo: [ :source |
			self withCloneOf: (self urlOf: source) options: self withoutFilesOption , ' --sparse' do: [ :location |
					| result |
					self git: 'sparse-checkout set --cone src/MCPLineEnds-A' in: location.
					self git: 'config extensions.worktreeConfig true' in: location.
					self git: 'config --worktree core.sparseCheckout true' in: location.
					result := self attach: location.
					self assert: (self resultIndicatesError: result).
					((self errorFrom: result) at: #commands) do: [ :each | self shellOutput: each ].
					self assertAttached: (self attach: location).
					self assert: (self git: 'config core.sparseCheckout' in: location) equals: 'true'.
					self deny: (location / 'src' / 'MCPLineEnds-B') exists ] ]
]

{ #category : 'helpers' }
MCPCloneTest >> urlOf: aLocation [
	"Git ignores the options of a clone that leave something out when it is given a path. On Windows, it reads the letter of a disk only right after the two slashes when the URL holds an escape."

	^ 'file://' , (aLocation pathString copyReplaceAll: '\' with: '/')
]

{ #category : 'helpers' }
MCPCloneTest >> withCloneOf: aSource options: aString do: aBlock [

	| location |
	location := self temporaryRepositoryLocationNamed: 'mcp clone'.
	self withCleanRepositoryNamed: self cloneName location: location do: [
			location parent ensureCreateDirectory.
			self
				git: (String streamContents: [ :stream |
							 stream << '-c core.autocrlf=false clone -q ' << aString << ' ' << (self shellQuote: aSource) << ' '
							 << (self shellQuote: location pathString) ])
				in: location parent.
			self git: 'config core.autocrlf false' in: location.
			aBlock value: location ]
]

{ #category : 'helpers' }
MCPCloneTest >> withTwoCommitsDo: aBlock [
	"The image holds what the last commit does."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'two' answering: '22' in: 'MCPLineEndsAlpha'.
			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Twenty-two')).
			aBlock value: location ]
]

{ #category : 'helpers' }
MCPCloneTest >> withoutFilesOption [
	"The options that have git leave the files on the remote, which the remote must allow. It is told on the command line, because on macOS git does not read the configuration of a remote whose path has an accent."

	^ '--filter=blob:none --upload-pack=' , (self shellQuote: 'git -c uploadpack.allowFilter=true upload-pack')
]
