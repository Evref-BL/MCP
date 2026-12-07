"
Calls a server's tools from code, as evaluate's code calls them through MCP class >> callTool:with:. A call goes the way a client's goes: its arguments checked against the tool's schema, a tool that changes code waiting for the others, and its record kept under the dispatch path via_code.

Each tool call is served with one of these, holding the call's server, its tool, its record, the caller of the call whose code made it, if code did, and what the serving process knows of the request it answers. The code the call runs thus calls tools as part of it, from whatever process runs it: each recorded within its record, as part of its request, and refusing the tool of that call and of every call it is part of, as tool_call refuses to call itself.

Outside any call a server's own has none of these: it records the calls it makes on their own, as part of no request.
"
Class {
	#name : 'MCPToolCaller',
	#superclass : 'Object',
	#instVars : [
		'server',
		'tool',
		'record',
		'request',
		'parent'
	],
	#category : 'MCP-Server',
	#package : 'MCP',
	#tag : 'Server'
}

{ #category : 'instance creation' }
MCPToolCaller class >> server: anMCP [
	"Calls anMCP's tools from code outside any call: each on its own, as part of no request."

	^ self server: anMCP tool: nil record: nil
]

{ #category : 'instance creation' }
MCPToolCaller class >> server: anMCP tool: aTool record: aRecord [
	"Calls anMCP's tools from the code a call to aTool runs, as part of that call: each within aRecord, the call's record, or on its own when the call keeps out of observability, as part of the request the call answers, and refusing aTool and the tools of the calls it is part of."

	^ self new
		  setServer: anMCP tool: aTool record: aRecord;
		  yourself
]

{ #category : 'calling' }
MCPToolCaller >> callTool: aToolName with: someArguments [
	"The result of the tool named aToolName, called with someArguments: a dictionary, or associations, from the names its input schema gives its arguments to their values. Its structuredContent holds its summary and data, or its error, and isError says which. The tool of the call in progress, or of a call it is part of, answers an error instead, as tool_call does when asked to call itself."

	(self runs: aToolName) ifTrue: [
			^ tool
				  errorResultText: ('{1} is running this code, which cannot call it.' format: { aToolName })
				  code: 'ToolCallsItself'
				  details: { (#tool -> aToolName) } asDictionary ].
	^ self duringRequestDo: [
			  server
				  toolResultNamed: aToolName
				  withParams: (someArguments ifNil: [ Dictionary new ] ifNotNil: [ someArguments asDictionary copy ])
				  dispatchPath: 'via_code'
				  parentRecord: record
				  answering: [ :result | result ] ]
]

{ #category : 'private' }
MCPToolCaller >> duringRequestDo: aBlock [
	"Runs aBlock as part of the request of the call I serve, whichever process runs it: the code a call runs may run in a process of its own, which knows nothing of that request. Serving none, as part of no request."

	^ (request inject: aBlock into: [ :inner :binding | [ binding key value: binding value during: inner ] ]) value
]

{ #category : 'testing' }
MCPToolCaller >> runs: aToolName [
	"Whether the call I serve, or a call it is part of, is a call to the tool named aToolName."

	^ (tool isNotNil and: [ tool name = aToolName ]) or: [ parent isNotNil and: [ parent runs: aToolName ] ]
]

{ #category : 'accessing' }
MCPToolCaller >> server [

	^ server
]

{ #category : 'initialization' }
MCPToolCaller >> setServer: anMCP tool: aTool record: aRecord [
	"Serving a call to aTool, I call as part of it and of the call whose code made it, if code did; serving none, as part of no request."

	server := anMCP.
	tool := aTool.
	record := aRecord.
	parent := aTool ifNotNil: [ MCPCurrentToolCaller value ].
	request := {
		           MCPRequestId.
		           MCPRequestMeta.
		           MCPRequestProtocolVersion } collect: [ :each | each -> (aTool ifNotNil: [ each value ]) ]
]
