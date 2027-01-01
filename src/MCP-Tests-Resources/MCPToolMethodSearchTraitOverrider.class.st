"
I use the trait `TMCPToolMethodSearchFixture` and define again one of its methods. The tests check that the tools see this method as mine, not as a copy.
"
Class {
	#name : 'MCPToolMethodSearchTraitOverrider',
	#superclass : 'Object',
	#traits : 'TMCPToolMethodSearchFixture',
	#classTraits : 'TMCPToolMethodSearchFixture classTrait',
	#category : 'MCP-Tests-Resources-MethodSearch',
	#package : 'MCP-Tests-Resources',
	#tag : 'MethodSearch'
}

{ #category : 'accessing' }
MCPToolMethodSearchTraitOverrider >> mcpTraitFixtureValue [

	^ 'overridden'
]
