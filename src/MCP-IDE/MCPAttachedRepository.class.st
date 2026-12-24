"
A Git checkout registered as it is, by repository_attach or repository_create: the user's own.

A Metacello load of a project whose name or URL matches a registered repository goes through that repository, whatever version the load names. Iceberg's Metacello adapter checks that version out in the checkout: the checkout leaves its branch, and Iceberg before Pharo 14 also discards uncommitted changes. When Git refuses the branch, because another worktree has it checked out, the current branch is moved to the version's commit instead, and its own commits are left to the reflog. My adapter, an MCPAttachedRepositoryMetacelloAdapter, reads the version from its commit and leaves the checkout alone.

	(repository metacelloAdapter: 'v1.0.0') packageNamed: 'Zoo-Core'
"
Class {
	#name : 'MCPAttachedRepository',
	#superclass : 'IceLibgitRepository',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'accessing' }
MCPAttachedRepository >> metacelloAdapter: version [

	^ MCPAttachedRepositoryMetacelloAdapter for: self withVersion: version
]
