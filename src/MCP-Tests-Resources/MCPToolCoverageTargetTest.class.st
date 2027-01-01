"
Fixture test class that the test_run tests run among other selections.
"
Class {
	#name : 'MCPToolCoverageTargetTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-Coverage',
	#package : 'MCP-Tests-Resources',
	#tag : 'Coverage'
}

{ #category : 'tests' }
MCPToolCoverageTargetTest >> testCoveredMethod [

	self assert: MCPToolCoverageTarget new coveredMethod equals: 2.
	self assert: MCPToolCoverageTarget classCoveredMethod equals: 3
]

{ #category : 'tests' }
MCPToolCoverageTargetTest >> testPartiallyCoveredMethod [

	self assert: (MCPToolCoverageTarget new partiallyCoveredMethod: 1) equals: 1
]
