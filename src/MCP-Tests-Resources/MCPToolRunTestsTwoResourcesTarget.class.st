"
Fixture test case with two resources, of which SUnit tears the second down first.
"
Class {
	#name : 'MCPToolRunTestsTwoResourcesTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'accessing' }
MCPToolRunTestsTwoResourcesTarget class >> resources [

	^ {
		  MCPToolRunTestsResource.
		  MCPToolRunTestsTroubledResource }
]

{ #category : 'tests' }
MCPToolRunTestsTwoResourcesTarget >> testBothAreAvailable [

	self assert: MCPToolRunTestsResource isAlreadyAvailable.
	self assert: MCPToolRunTestsTroubledResource isAlreadyAvailable
]
