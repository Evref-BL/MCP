Extension { #name : 'MCPRepositoryWorkingCopyCommand' }

{ #category : '*MCP-IDE-Compatibility-From12' }
MCPRepositoryWorkingCopyCommand >> fileOut: aVersion in: aRepository through: aWriterClass [
	"From Pharo 12 on, the image writes Tonel 3, the latest version, unless the checkout pins another."

	aWriterClass forInternalStoreFileOut: aVersion on: aRepository
]
