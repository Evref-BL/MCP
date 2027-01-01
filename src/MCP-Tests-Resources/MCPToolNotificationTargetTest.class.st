"
SUnit fixture for notifications emitted by code under test.
"
Class {
	#name : 'MCPToolNotificationTargetTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'tests' }
MCPToolNotificationTargetTest >> testSignalsNotification [

	self assert: MCPToolNestedNotification signal equals: 'nested-mcpDefaultAction'
]
