Extension { #name : 'Error' }

{ #category : '*MCP-IDE' }
Error >> mcpAddToolErrorDetailsTo: aDictionary [
	"Iceberg signals a plain Error when it finds no .git/config above the directory a gitlocal:// URL names, as in a Git worktree, whose .git is a file. The text is looked at first: an error that was never signalled has no receiver."

	| repositoryType |
	(self mcpMessageText includesSubstring: '.git/config') ifFalse: [ ^ aDictionary ].
	repositoryType := self receiver.
	(repositoryType isKindOf: IceGitLocalRepositoryType) ifTrue: [
			aDictionary at: #note put: (String streamContents: [ :stream |
						 stream
						 <<
						 'Iceberg reads a gitlocal:// URL in a clone only. To load the files of a Git worktree, or files in no repository, use tonel'
						 << (repositoryType location withoutPrefix: 'gitlocal') << '.' ]) ].
	^ aDictionary
]
