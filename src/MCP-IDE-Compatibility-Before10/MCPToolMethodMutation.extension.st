Extension { #name : 'MCPToolMethodMutation' }

{ #category : '*MCP-IDE-Compatibility-Before10' }
MCPToolMethodMutation >> useIsEmptyNotSizeRuleClass [
	"Pharo 10 renamed this rule ReUseIsEmptyNotSizeRule."

	^ ReConsistencyCheckRule
]
