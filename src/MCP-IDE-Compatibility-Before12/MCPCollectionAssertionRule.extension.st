Extension { #name : 'MCPCollectionAssertionRule' }

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPCollectionAssertionRule class >> denyEmptyAsksOnlyIsEmpty [
	"Before Pharo 12, denyEmpty: asks its argument isNotEmpty, which an object answering isEmpty need not understand."

	^ false
]
