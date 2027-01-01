"
Test fixture answering a result whose structured content has no JSON form, to show that a result a response cannot carry is the tool's error.
"
Class {
	#name : 'MCPUnencodableResultTestTool',
	#superclass : 'MCPExternalTestTool',
	#category : 'MCP-Tests-Resources-Catalog',
	#package : 'MCP-Tests-Resources',
	#tag : 'Catalog'
}

{ #category : 'metadata' }
MCPUnencodableResultTestTool class >> toolName [

	^ 'unencodable_result_test_tool'
]

{ #category : 'metadata' }
MCPUnencodableResultTestTool >> description [

	^ 'Test fixture answering a result that has no JSON form.'
]

{ #category : 'executing' }
MCPUnencodableResultTestTool >> executeWithRequest: aRequest [

	^ self successResultText: 'Answered a value JSON has no form for.' data: { (#value -> Object new) } asDictionary
]
