"
Fixture test case used by test_run tests.
"
Class {
	#name : 'MCPToolRunTestsTimeLimitTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'accessing' }
MCPToolRunTestsTimeLimitTarget class >> defaultTimeLimit [

	^ 100 milliSeconds
]

{ #category : 'tests' }
MCPToolRunTestsTimeLimitTarget >> testWaitsTooLong [
	"This is a fixture test method; outlasting the class's time limit is intentional and exercised by MCP test-running tool tests."

	(Delay forSeconds: 3) wait
]
