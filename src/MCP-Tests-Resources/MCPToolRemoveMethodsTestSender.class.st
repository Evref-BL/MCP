"
Fixture class that keeps senders for forced method-removal tests.
"
Class {
	#name : 'MCPToolRemoveMethodsTestSender',
	#superclass : 'Object',
	#category : 'MCP-Tests-Resources-Mutations',
	#package : 'MCP-Tests-Resources',
	#tag : 'Mutations'
}

{ #category : 'tests' }
MCPToolRemoveMethodsTestSender >> sendProtectedRemovalTarget [

	^ MCPToolRemoveMethodsTestTarget new externallyReferencedBatchRemoval
]
