Extension { #name : 'EpClassModification' }

{ #category : '*MCP-IDE' }
EpClassModification >> mcpKeepsDefinition [

	^ MCPLostClassChange definition: oldClass becomesTheSameAs: newClass
]
