Extension { #name : 'MCPClassCommand' }

{ #category : '*MCP-IDE-Compatibility-Before14' }
MCPClassCommand >> compilingUndeclaredVariables: aBlock [
	"Before Pharo 14, a method that reads an undeclared variable compiles with a warning."

	^ aBlock value
]
