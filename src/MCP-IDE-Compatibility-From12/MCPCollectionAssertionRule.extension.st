Extension { #name : 'MCPCollectionAssertionRule' }

{ #category : '*MCP-IDE-Compatibility-From12' }
MCPCollectionAssertionRule class >> denyEmptyAsksOnlyIsEmpty [
	"From Pharo 12 on, denyEmpty: asks its argument only isEmpty."

	^ true
]
