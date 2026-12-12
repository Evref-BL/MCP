Extension { #name : 'MCPGitRepositoryMetadata' }

{ #category : '*MCP-IDE-Compatibility-Before14' }
MCPGitRepositoryMetadata >> fileErrors [
	"Before Pharo 14, the errors of the file system are FileSystemError, apart from FileException."

	^ FileException , FileSystemError
]
