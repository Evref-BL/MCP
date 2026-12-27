Extension { #name : 'MCPLostClassChange' }

{ #category : '*MCP-IDE-Compatibility-From10' }
MCPLostClassChange >> installDefinition: aSource [

	(self class compiler evaluate: aSource) fluidInstall
]
