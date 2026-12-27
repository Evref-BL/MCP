Extension { #name : 'EpTraitModification' }

{ #category : '*MCP-IDE' }
EpTraitModification >> mcpKeepsDefinition [

	^ MCPLostClassChange definition: oldTrait becomesTheSameAs: newTrait
]
