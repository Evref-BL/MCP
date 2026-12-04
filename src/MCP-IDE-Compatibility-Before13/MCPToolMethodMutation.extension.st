Extension { #name : 'MCPToolMethodMutation' }

{ #category : '*MCP-IDE-Compatibility-Before13' }
MCPToolMethodMutation >> assertWithBooleanEqualityRuleClass [
	"Pharo 12 has no such rule, so it is looked up by name: nil where it is absent."

	^ self class environment at: #ReAssertWithBooleanEqualtiyRule ifAbsent: [ nil ]
]
