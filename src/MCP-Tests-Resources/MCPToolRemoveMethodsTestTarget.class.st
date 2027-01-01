"
Fixture class whose methods are removed by method-removal tests.
"
Class {
	#name : 'MCPToolRemoveMethodsTestTarget',
	#superclass : 'Object',
	#category : 'MCP-Tests-Resources-Mutations',
	#package : 'MCP-Tests-Resources',
	#tag : 'Mutations'
}

{ #category : 'tests' }
MCPToolRemoveMethodsTestTarget class >> firstClassBatchRemoval [

	^ self secondClassBatchRemoval + 1
]

{ #category : 'tests' }
MCPToolRemoveMethodsTestTarget class >> secondClassBatchRemoval [

	^ 7
]

{ #category : 'tests' }
MCPToolRemoveMethodsTestTarget >> externallyReferencedBatchRemoval [

	^ 5
]

{ #category : 'tests' }
MCPToolRemoveMethodsTestTarget >> firstBatchRemoval [

	^ self secondBatchRemoval + 1
]

{ #category : 'tests' }
MCPToolRemoveMethodsTestTarget >> secondBatchRemoval [

	^ 2
]
