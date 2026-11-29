"
A Git checkout registered as it is, by repository_attach or by repository_create in a directory that exists: the user's own.

A Metacello load of a project whose name or URL matches a registered repository reads its packages from the working copy, through the repository's Metacello adapter. Iceberg's adapter checks out the version the load names whenever the head's description differs from it, with the force strategy: uncommitted changes are discarded and the branch is left for a detached head, also when the clone is already at that commit. My adapter, an MCPAttachedRepositoryMetacelloAdapter, leaves a clone at the version's commit as it is and refuses to check out over uncommitted changes, as pharo-vcs/iceberg#2102 does.

I go once every Pharo version MCP supports ships an Iceberg with that change; until then my methods override Iceberg's with the same behaviour.
"
Class {
	#name : 'MCPAttachedRepository',
	#superclass : 'IceLibgitRepository',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'testing' }
MCPAttachedRepository >> hasUncommittedFileChanges [
	"Whether a file git tracks differs from the head commit, staged or not. Files git does not track, new or ignored, do not count"

	| untracked changed |
	self isValid ifFalse: [ ^ false ].
	untracked := LGitStatusTypeEnum git_status_wt_new value | LGitStatusTypeEnum git_status_ignored value.
	changed := false.
	self handleLibgitError: [
			self repositoryHandle index allFilesStatusDo: [ :path :status :payload |
					(status bitClear: untracked) = 0 ifFalse: [ changed := true ].
					0 ] ].
	^ changed
]

{ #category : 'accessing' }
MCPAttachedRepository >> metacelloAdapter: version [

	^ MCPAttachedRepositoryMetacelloAdapter for: self withVersion: version
]
