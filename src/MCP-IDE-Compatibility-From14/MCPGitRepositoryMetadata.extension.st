Extension { #name : 'MCPGitRepositoryMetadata' }

{ #category : '*MCP-IDE-Compatibility-From14' }
MCPGitRepositoryMetadata >> fileErrors [
	"Since Pharo 14, FileException covers the errors of the file system: FileSystemError is a deprecated name of it."

	^ FileException
]
