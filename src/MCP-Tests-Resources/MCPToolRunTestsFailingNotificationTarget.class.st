"
SUnit fixture for a notification whose default action signals an error: one test expects the error, the other does not.
"
Class {
	#name : 'MCPToolRunTestsFailingNotificationTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'tests' }
MCPToolRunTestsFailingNotificationTarget >> testExpectsTheError [

	self should: [ MCPToolFailingNotification signal ] raise: ZeroDivide
]

{ #category : 'tests' }
MCPToolRunTestsFailingNotificationTarget >> testLeavesTheError [

	MCPToolFailingNotification signal
]
