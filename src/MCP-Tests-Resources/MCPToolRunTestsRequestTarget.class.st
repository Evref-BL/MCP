"
Fixture test case used by test_run tests: it sees no request, as a test run anywhere else does.
"
Class {
	#name : 'MCPToolRunTestsRequestTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests-Resources'
}

{ #category : 'tests' }
MCPToolRunTestsRequestTarget >> testSeesNoRequest [
	"This is a fixture test method, intentionally exercised by MCP test-running tool tests."

	self assert: MCPRequestId value isNil.
	self assert: MCPRequestMeta value isNil.
	self assert: MCPRequestProtocolVersion value isNil
]
