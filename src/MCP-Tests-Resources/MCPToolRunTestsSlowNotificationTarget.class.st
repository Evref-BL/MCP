"
Fixture test case used by test_run tests: one test passes its time limit while a notification it signalled is resumed, and the other passes.
"
Class {
	#name : 'MCPToolRunTestsSlowNotificationTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'accessing' }
MCPToolRunTestsSlowNotificationTarget class >> defaultTimeLimit [

	^ 100 milliSeconds
]

{ #category : 'tests' }
MCPToolRunTestsSlowNotificationTarget >> testPasses [

	self assert: true
]

{ #category : 'tests' }
MCPToolRunTestsSlowNotificationTarget >> testSignalsASlowNotification [
	"This is a fixture test method; outlasting the class's time limit is intentional and exercised by MCP test-running tool tests."

	MCPToolSlowNotification signal
]
