"
A Git checkout registered as it is, by repository_attach or repository_create: the user's own.

A Metacello load of a project whose name or URL matches a registered repository goes through that repository, whatever version the load names. Iceberg's Metacello adapter checks that version out in the checkout: the checkout leaves its branch, and Iceberg before Pharo 14 also discards uncommitted changes. When Git refuses the branch, because another worktree has it checked out, the current branch is moved to the version's commit instead, and its own commits are left to the reflog. My adapter, an MCPAttachedRepositoryMetacelloAdapter, reads the version from its commit and leaves the checkout alone.

I read clones that Iceberg refuses. In a shallow clone, a commit has only the parents that the clone holds. A remote whose URL is a path, relative or on a Windows disk, is read as a file URL, and a slash that ends the URL is dropped. One that Iceberg cannot read at all is left out of my remotes, and is an IceUndefinedRemote when asked for by its name.

	(repository metacelloAdapter: 'v1.0.0') packageNamed: 'Zoo-Core'

"
Class {
	#name : 'MCPAttachedRepository',
	#superclass : 'IceLibgitRepository',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'private - commits' }
MCPAttachedRepository >> commitFromGitCommit: aLGitCommit [
	"A shallow clone lacks the parents of its oldest commits. Git takes such a commit as one without parents, and libgit2 finds none to answer. The commit is not cached, so that a fetch can bring its parents."

	^ [ super commitFromGitCommit: aLGitCommit ]
		  on: LGit_GIT_ENOTFOUND
		  do: [
				  IceGitCommit new
					  id: aLGitCommit id hexString;
					  author: aLGitCommit author name;
					  datetime: aLGitCommit time asDateAndTime;
					  ancestorIds: (self parentIdsInCloneOf: aLGitCommit);
					  comment: aLGitCommit message;
					  repository: self;
					  yourself ]
]

{ #category : 'private' }
MCPAttachedRepository >> endsWithSlash: aString [

	^ aString endsWith: '/'
]

{ #category : 'private' }
MCPAttachedRepository >> fileUrlOf: aString [
	"The URL of a path, taken from the checkout as git takes it. Nil when a colon comes before any slash, except after the letter of a disk: this is a URL, or a path on another host."

	| colon |
	colon := (aString copyUpTo: $/) indexOf: $:.
	colon > 2 ifTrue: [ ^ nil ].
	^ (self location asFileReference resolveString: aString) canonicalize asZnUrl printString
]

{ #category : 'initialization' }
MCPAttachedRepository >> initialize [

	super initialize.
	self workingCopy: (MCPAttachedWorkingCopy repository: self)
]

{ #category : 'testing' }
MCPAttachedRepository >> mcpIsAttached [

	^ true
]

{ #category : 'accessing' }
MCPAttachedRepository >> metacelloAdapter: version [

	^ MCPAttachedRepositoryMetacelloAdapter for: self withVersion: version
]

{ #category : 'private' }
MCPAttachedRepository >> parentIdsInCloneOf: aLGitCommit [
	"The parents the clone has: a missing one is what makes a shallow clone."

	^ Array streamContents: [ :stream |
			  1 to: aLGitCommit numberOfParents do: [ :position |
					  [ stream nextPut: (aLGitCommit parentAt: position) id hexString ]
						  on: LGit_GIT_ENOTFOUND
						  do: [ :missing | missing return ] ] ]
]

{ #category : 'private' }
MCPAttachedRepository >> remoteNamed: aName at: aString [
	"Nil for a URL that Iceberg does not read and that is no path: git still reads it. Iceberg takes what follows the last slash for the name of the project. Git ignores a slash that ends the URL, so the remote has the URL without it."

	| remote |
	remote := [ IceGitRemote url: (aString trimRight: [ :each | each = $/ ]) ]
		          on: self unreadableURLErrors
		          do: [ (self fileUrlOf: aString) ifNotNil: [ :url | IceGitRemote url: url ] ].
	^ remote ifNotNil: [
			  remote
				  name: aName;
				  localRepository: self;
				  yourself ]
]

{ #category : 'API - remotes' }
MCPAttachedRepository >> remoteNamed: aName ifAbsent: aBlock [
	"The remote as remotes answers it. One that Iceberg cannot read is not absent: it is a remote without branches, with the URL that git has. Metacello asks each registered repository for its origin when it loads a project from a Git host, so an error here would stop loads that have nothing to do with this repository."

	| isAbsent remote url |
	isAbsent := false.
	remote := [
		          super remoteNamed: aName ifAbsent: [
				          isAbsent := true.
				          nil ] ]
		          on: self unreadableURLErrors
		          do: [ nil ].
	isAbsent ifTrue: [ ^ aBlock value ].
	(remote isNotNil and: [ (self endsWithSlash: remote url) not ]) ifTrue: [ ^ remote ].
	url := (self repositoryHandle allRemotes detect: [ :each | each remoteName = aName ]) url.
	^ (self remoteNamed: aName at: url) ifNil: [
			  IceUndefinedRemote new
				  name: aName;
				  basicUrl: url;
				  localRepository: self;
				  yourself ]
]

{ #category : 'API - remotes' }
MCPAttachedRepository >> remotes [
	"Git takes any path as the URL of a remote, and any text in a URL. Iceberg takes a URL it knows, or a path that starts with a slash."

	| remotes |
	remotes := [ super remotes ]
		           on: self unreadableURLErrors
		           do: [ nil ].
	(remotes isNotNil and: [ remotes noneSatisfy: [ :each | self endsWithSlash: each url ] ]) ifTrue: [ ^ remotes ].
	^ self repositoryHandle allRemotes collect: [ :each | self remoteNamed: each remoteName at: each url ] thenReject: #isNil
]

{ #category : 'private' }
MCPAttachedRepository >> unreadableURLErrors [
	"Iceberg signals its own error for a URL of a kind it does not know. It fails in any way on one whose path it does not expect, such as a path that is empty or ends in a slash. Its other errors are those of git."

	^ IceWrongUrl , (Error - IceError)
]
