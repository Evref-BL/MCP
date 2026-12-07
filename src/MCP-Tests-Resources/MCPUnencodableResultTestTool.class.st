"
Test fixture answering a result that has no JSON form, a key that is not a name, to show that a result a response cannot carry is the tool's error.
"
Class {
	#name : 'MCPUnencodableResultTestTool',
	#superclass : 'MCPExternalTestTool',
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests-Resources'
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

	^ self successResultText: 'Answered a key that is not a name.' data: { (3 -> 4) } asDictionary
]
