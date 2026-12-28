Extension { #name : 'IceRepository' }

{ #category : '*MCP-IDE' }
IceRepository >> mcpHasCheckout [
	"Whether anything is where the repository is registered. A load from a remote registers one with no location, and a deleted checkout leaves its location holding nothing."

	^ self location ifNil: [ false ] ifNotNil: [ :aReference | aReference exists ]
]

{ #category : '*MCP-IDE' }
IceRepository >> mcpIsAttached [
	"Whether my checkout is the user's own, which MCP registered as it was. Iceberg makes and moves the others itself."

	^ false
]

{ #category : '*MCP-IDE' }
IceRepository >> mcpLocationString [
	"Where the repository is, as the repository tools name it: empty for one registered without a location."

	^ self location ifNil: [ '' ] ifNotNil: [ :aReference | aReference pathString ]
]

{ #category : '*MCP-IDE' }
IceRepository >> mcpProjectNames [
	"What the project in my checkout is called, besides the name I am registered under, which for a worktree is that of its folder: what its remotes call it, and its baseline when it has only one. Several baselines are parts of a project, or projects it holds copies of."

	| baselines names |
	names := (MCPGitRepositoryMetadata forRepository: self) remoteRepositoryNames.
	baselines := self workingCopy packageNames select: [ :each | each beginsWith: 'BaselineOf' ].
	baselines size = 1 ifTrue: [ names add: (baselines anyOne asString withoutPrefix: 'BaselineOf') ].
	^ names
]
