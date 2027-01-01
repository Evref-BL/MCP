"
Concrete MCPTool subclass in a non-MCP package used to verify MCP contract tests do not reject downstream extension tools.
"
Class {
	#name : 'MCPExternalTestTool',
	#superclass : 'MCPTool',
	#category : 'MCP-Tests-Resources-Catalog',
	#package : 'MCP-Tests-Resources',
	#tag : 'Catalog'
}

{ #category : 'metadata' }
MCPExternalTestTool class >> groupName [

	^ 'external-tests'
]

{ #category : 'metadata' }
MCPExternalTestTool class >> shouldAutoRegister [
	"A fixture is not a tool anyone asked for, and an image that loads MCP's tests serves MCP too, so every fixture says so itself rather than relying on the package it sits in."

	^ false
]

{ #category : 'metadata' }
MCPExternalTestTool class >> toolName [

	^ 'external_test_tool'
]

{ #category : 'metadata' }
MCPExternalTestTool >> buildInputSchema [

	^ MCPStructureInputSchema properties: #(  ) required: #(  )
]

{ #category : 'metadata' }
MCPExternalTestTool >> description [

	^ 'Test fixture for external MCP tool extensions.'
]

{ #category : 'executing' }
MCPExternalTestTool >> executeWithRequest: aRequest [

	^ self successResultText: 'External test tool executed.' data: Dictionary new
]

{ #category : 'testing' }
MCPExternalTestTool >> shouldRecordObservability [

	^ false
]

{ #category : 'metadata' }
MCPExternalTestTool >> title [

	^ 'External Test Tool'
]
