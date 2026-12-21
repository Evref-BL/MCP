Extension { #name : 'MCPStructureToolAnnotations' }

{ #category : '*MCP-Deprecated4' }
MCPStructureToolAnnotations class >> mayModify [
	"A tool that gives no hint may destroy, as the MCP specification reads it: say so with destructive, or that it only adds with additive"

	self
		deprecated: 'Say whether the tool destroys what it changes'
		transformWith: '`@receiver mayModify' -> '`@receiver destructive'.
	^ self destructive
]
