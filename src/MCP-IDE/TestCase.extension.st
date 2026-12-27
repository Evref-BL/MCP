Extension { #name : 'TestCase' }

{ #category : '*MCP-IDE' }
TestCase >> mcpParameterPrintStrings [

	^ #(  )
]

{ #category : '*MCP-IDE' }
TestCase >> mcpTestCasesDo: aBlock [
	"A suite may hold cases and suites, and each hands out its cases."

	aBlock value: self
]
