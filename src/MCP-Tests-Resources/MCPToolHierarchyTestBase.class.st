"
Base fixture class in the hierarchy used by scope and lookup tests.
"
Class {
	#name : 'MCPToolHierarchyTestBase',
	#superclass : 'Object',
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests-Resources'
}

{ #category : 'accessing' }
MCPToolHierarchyTestBase >> baseHierarchySender [

	^ self hierarchyTarget
]

{ #category : 'accessing' }
MCPToolHierarchyTestBase >> hierarchyProbe [

	^ 'base'
]

{ #category : 'accessing' }
MCPToolHierarchyTestBase >> hierarchyTarget [

	^ 'base-target'
]
