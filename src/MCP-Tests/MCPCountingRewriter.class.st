"
A rewriter that counts the times it parses a method, once for each pass. For example, a rule that matches nothing takes one.
"
Class {
	#name : 'MCPCountingRewriter',
	#superclass : 'MCPSettlingRewriter',
	#instVars : [
		'parseCount'
	],
	#category : 'MCP-Tests-Support',
	#package : 'MCP-Tests',
	#tag : 'Support'
}

{ #category : 'initialization' }
MCPCountingRewriter >> initialize [

	super initialize.
	parseCount := 0
]

{ #category : 'private' }
MCPCountingRewriter >> parse: aSource of: aMethodNode [

	parseCount := parseCount + 1.
	^ super parse: aSource of: aMethodNode
]

{ #category : 'accessing' }
MCPCountingRewriter >> parseCount [

	^ parseCount
]
