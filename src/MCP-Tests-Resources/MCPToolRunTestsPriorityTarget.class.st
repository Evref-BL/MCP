"
Fixture test case used by test_run tests: it runs where Pharo's own runners run tests, at the priority Pharo gives user code.
"
Class {
	#name : 'MCPToolRunTestsPriorityTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'tests' }
MCPToolRunTestsPriorityTarget >> testRunsAtTheUserCodePriority [
	"This is a fixture test method, intentionally exercised by MCP test-running tool tests, which run it from the priority a call is served at."

	self assert: Processor activePriority equals: Processor userSchedulingPriority
]
