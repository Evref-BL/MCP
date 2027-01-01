"
Child fixture class in the hierarchy used by scope and lookup tests.
"
Class {
	#name : 'MCPToolHierarchyTestChild',
	#superclass : 'MCPToolHierarchyTestMid',
	#category : 'MCP-Tests-Resources-MethodSearch',
	#package : 'MCP-Tests-Resources',
	#tag : 'MethodSearch'
}

{ #category : 'testing' }
MCPToolHierarchyTestChild >> childHierarchySender [

	^ self hierarchyTarget
]

{ #category : 'accessing' }
MCPToolHierarchyTestChild >> hierarchyProbe [

	^ 'child'
]
