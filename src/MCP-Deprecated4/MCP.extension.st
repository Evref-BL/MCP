Extension { #name : 'MCP' }

{ #category : '*MCP-Deprecated4' }
MCP >> adoptUsersToolChoice [

	self
		deprecated: 'The user''s configuration covers prompts and resources too'
		transformWith: '`@receiver adoptUsersToolChoice' -> '`@receiver adoptUsersConfiguration'.
	self adoptUsersConfiguration
]
