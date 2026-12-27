Extension { #name : 'TestSuite' }

{ #category : '*MCP-IDE' }
TestSuite >> mcpTestCasesDo: aBlock [

	self tests do: [ :each | each mcpTestCasesDo: aBlock ]
]
