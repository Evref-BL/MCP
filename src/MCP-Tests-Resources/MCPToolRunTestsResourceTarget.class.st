"
Fixture test case whose two tests share one resource.
"
Class {
	#name : 'MCPToolRunTestsResourceTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests-Resources'
}

{ #category : 'accessing' }
MCPToolRunTestsResourceTarget class >> resources [

	^ { MCPToolRunTestsResource }
]

{ #category : 'tests' }
MCPToolRunTestsResourceTarget >> testOne [

	self assert: MCPToolRunTestsResource isAlreadyAvailable
]

{ #category : 'tests' }
MCPToolRunTestsResourceTarget >> testTwo [

	self assert: MCPToolRunTestsResource isAlreadyAvailable
]
