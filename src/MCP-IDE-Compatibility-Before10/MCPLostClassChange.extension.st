Extension { #name : 'MCPLostClassChange' }

{ #category : '*MCP-IDE-Compatibility-Before10' }
MCPLostClassChange >> installDefinition: aSource [
	"Before Pharo 10, evaluating a definition installs it."

	self class compiler evaluate: aSource
]
