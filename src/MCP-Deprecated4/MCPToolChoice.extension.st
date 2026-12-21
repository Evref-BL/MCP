Extension { #name : 'MCPToolChoice' }

{ #category : '*MCP-Deprecated4' }
MCPToolChoice class >> of: someUserSettings [

	self
		deprecated: 'The choice of tools is a section of the user''s configuration'
		transformWith: '`@receiver of: `@settings' -> '(MCPUserConfiguration of: `@settings) tools'.
	^ (MCPUserConfiguration of: someUserSettings) tools
]
