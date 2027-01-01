"
Fixture test resource that keeps when it was set up and torn down, so a test_run test can tell whether a run leaves it behind.
"
Class {
	#name : 'MCPToolRunTestsResource',
	#superclass : 'TestResource',
	#classVars : [
		'Events'
	],
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'accessing' }
MCPToolRunTestsResource class >> events [

	^ Events ifNil: [ Events := OrderedCollection new ]
]

{ #category : 'running' }
MCPToolRunTestsResource class >> forgetEvents [

	self reset.
	Events := nil
]

{ #category : 'running' }
MCPToolRunTestsResource >> setUp [

	super setUp.
	self class events add: #setUp
]

{ #category : 'running' }
MCPToolRunTestsResource >> tearDown [

	self class events add: #tearDown.
	super tearDown
]
