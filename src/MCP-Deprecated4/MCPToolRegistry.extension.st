Extension { #name : 'MCPToolRegistry' }

{ #category : '*MCP-Deprecated4' }
MCPToolRegistry >> toolChoice [

	self deprecated: 'Every registry takes the user''s choice now' transformWith: '`@receiver toolChoice' -> '`@receiver choice'.
	^ self choice
]

{ #category : '*MCP-Deprecated4' }
MCPToolRegistry >> toolChoice: aToolChoice [

	self
		deprecated: 'Every registry takes the user''s choice now'
		transformWith: '`@receiver toolChoice: `@choice' -> '`@receiver choice: `@choice'.
	self choice: aToolChoice
]
