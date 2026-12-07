"
Calls a server's tools from code, as evaluate's code calls them through MCP class >> callTool:with:. A call goes the way a client's goes: its arguments checked against the tool's schema, a tool that changes code waiting for the others, and its record kept under the dispatch path via_code.

Each tool call is served with one of these, holding the call's server, its record, and what the serving process knows of the request it answers. The code the call runs thus calls tools as part of it, from whatever process runs it: each recorded within its record, and as part of its request. It may call any tool, the one running it included: code that evaluate's code evaluates runs with limits of its own, and stops when the code calling it stops.

Outside any call a server's own has none of these: it records the calls it makes on their own, as part of no request.
"
Class {
	#name : 'MCPToolCaller',
	#superclass : 'Object',
	#instVars : [
		'server',
		'record',
		'request'
	],
	#category : 'MCP-Server',
	#package : 'MCP',
	#tag : 'Server'
}

{ #category : 'accessing' }
MCPToolCaller class >> requestVariables [
	"What a process serving a call knows of the request it answers."

	^ {
		  MCPRequestId.
		  MCPRequestMeta.
		  MCPRequestProtocolVersion }
]

{ #category : 'instance creation' }
MCPToolCaller class >> server: anMCP [
	"Calls anMCP's tools from code outside any of its calls: each on its own, as part of no request."

	^ self new setServer: anMCP record: nil request: (self requestVariables collect: [ :each | each -> nil ])
]

{ #category : 'instance creation' }
MCPToolCaller class >> server: anMCP record: aRecord [
	"Calls anMCP's tools from the code a call this process serves runs, as part of that call: each within aRecord, the call's record, or on its own when the call keeps out of observability, and as part of the request the call answers."

	^ self new setServer: anMCP record: aRecord request: (self requestVariables collect: [ :each | each -> each value ])
]

{ #category : 'calling' }
MCPToolCaller >> callTool: aToolName with: someArguments [
	"The result of the tool named aToolName, called with someArguments: a dictionary, or associations, from the names its input schema gives its arguments to their values. Its structuredContent holds its summary and data, or its error, and isError says which. Any tool, the one whose call runs this code included: code that evaluate's code evaluates runs with limits of its own, and stops when this code stops."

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

{ #category : 'accessing' }
MCPToolCaller >> server [

	^ server
]

{ #category : 'initialization' }
MCPToolCaller >> setServer: anMCP record: aRecord request: someBindings [

	server := anMCP.
	record := aRecord.
	request := someBindings
]
