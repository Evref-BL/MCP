"
Calls a server's tools from code, as evaluate's code calls them through MCP class >> callTool:with:. A call goes the way a client's goes: its arguments checked against the tool's schema, a tool that changes code waiting for the others, and its record kept under the dispatch path via_code.

Each tool call is served with one of these, holding the call's server, its tool, its record and what the serving process knows of the request it answers, so that the code the call runs calls tools as part of it, from whatever process runs it: each recorded within its record, as part of its request, and its own tool refused, as tool_call refuses to call itself. Outside any call a server's own has none of these, and records the calls it makes on their own.
"
Class {
	#name : 'MCPToolCaller',
	#superclass : 'Object',
	#instVars : [
		'server',
		'tool',
		'record',
		'request'
	],
	#category : 'MCP-Server',
	#package : 'MCP',
	#tag : 'Server'
}

{ #category : 'instance creation' }
MCPToolCaller class >> server: anMCP [
	"Calls anMCP's tools from code outside any call."

	^ self server: anMCP tool: nil record: nil
]

{ #category : 'instance creation' }
MCPToolCaller class >> server: anMCP tool: aTool record: aRecord [
	"Calls anMCP's tools from the code a call to aTool runs, each recorded within aRecord, the call's record, or on its own when the call keeps out of observability."

	^ self new
		  setServer: anMCP tool: aTool record: aRecord;
		  yourself
]

{ #category : 'calling' }
MCPToolCaller >> callTool: aToolName with: someArguments [
	"The result of the tool named aToolName, called with someArguments: a dictionary, or associations, from the names its input schema gives its arguments to their values. Its structuredContent holds its summary and data, or its error, and isError says which. The tool of the call in progress answers an error instead, as tool_call does when asked to call itself."

	tool ifNotNil: [ :calling |
			aToolName = calling name ifTrue: [
					^ calling
						  errorResultText: ('{1} cannot be called from the code it runs.' format: { aToolName })
						  code: 'ToolCallsItself'
						  details: { (#tool -> aToolName) } asDictionary ] ].
	^ self duringRequestDo: [
			  server
				  toolResultNamed: aToolName
				  withParams: (someArguments ifNil: [ Dictionary new ] ifNotNil: [ someArguments asDictionary copy ])
				  dispatchPath: 'via_code'
				  parentRecord: record ]
]

{ #category : 'private' }
MCPToolCaller >> duringRequestDo: aBlock [
	"Runs aBlock as part of the request I was made in, whichever process runs it: the code a call runs may run in a process of its own, which knows nothing of that request."

	^ (request inject: aBlock into: [ :inner :binding | [ binding key value: binding value during: inner ] ]) value
]

{ #category : 'accessing' }
MCPToolCaller >> server [

	^ server
]

{ #category : 'initialization' }
MCPToolCaller >> setServer: anMCP tool: aTool record: aRecord [

	server := anMCP.
	tool := aTool.
	record := aRecord.
	request := {
		           MCPRequestId.
		           MCPRequestMeta.
		           MCPRequestProtocolVersion } collect: [ :each | each -> each value ]
]
