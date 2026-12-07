"
Calls a server's tools from code, as evaluate's code calls them through MCP class >> callTool:with:. A call goes the way a client's goes: its arguments checked against the tool's schema, a tool that changes code waiting for the others, and its record kept under the dispatch path via_code.

Each tool call is served with one of these, holding the call's server, its record, what the serving process knows of the request it answers, and how deep the call is nested in calls made from code. The code the call runs thus calls tools as part of it, from whatever process runs it: each recorded within its record, and as part of its request. It may call any tool, the one running it included: code that evaluate's code evaluates runs with limits of its own, and stops when the code calling it stops. Only nesting is bounded, as code calling the tool that runs it again would nest without end.

Outside any call a server's own has none of these: it records the calls it makes on their own, as part of no request.
"
Class {
	#name : 'MCPToolCaller',
	#superclass : 'Object',
	#instVars : [
		'server',
		'record',
		'request',
		'depth'
	],
	#category : 'MCP-Server',
	#package : 'MCP',
	#tag : 'Server'
}

{ #category : 'accessing' }
MCPToolCaller class >> callDepthLimit [
	"How deep calls may nest in calls made from code: far past any code calling tools on purpose, and reached in moments by code calling the tool that runs it again, each level of which holds processes of its own."

	^ 100
]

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

	^ self new
		  setServer: anMCP
		  record: nil
		  request: (self requestVariables collect: [ :each | each -> nil ])
		  depth: 0
]

{ #category : 'instance creation' }
MCPToolCaller class >> server: anMCP record: aRecord [
	"Calls anMCP's tools from the code a call this process serves runs, as part of that call: each within aRecord, the call's record, or on its own when the call keeps out of observability, and as part of the request the call answers. The call is nested one deeper than the call whose code made it, if code did."

	^ self new
		  setServer: anMCP
		  record: aRecord
		  request: (self requestVariables collect: [ :each | each -> each value ])
		  depth: (MCPCurrentToolCaller value ifNil: [ 0 ] ifNotNil: [ :caller | caller depth ]) + 1
]

{ #category : 'accessing' }
MCPToolCaller class >> stoppingPriorityAbove: aPriority [
	"The priority a stop runs at to stop code at aPriority that waits for a call it made: just above it, since the call may run code at that same priority, which would keep a stop at it from running whenever that code computes. The code's own frames unwind at aPriority again once the call has stopped what it ran."

	^ aPriority + 1
]

{ #category : 'calling' }
MCPToolCaller >> callTool: aToolName with: someArguments [
	"The result of the tool named aToolName, called with someArguments: a dictionary, or associations, from the names its input schema gives its arguments to their values. Its structuredContent holds its summary and data, or its error, and isError says which. Any tool, the one whose call runs this code included: code that evaluate's code evaluates runs with limits of its own, and stops when this code stops."

	| priority |
	priority := Processor activePriority.
	^ [
		  self duringRequestDo: [
				  server
					  toolResultNamed: aToolName
					  withParams: (someArguments ifNil: [ Dictionary new ] ifNotNil: [ someArguments asDictionary copy ])
					  dispatchPath: 'via_code'
					  parentRecord: record
					  answering: [ :result | result ] ] ] ifCurtailed: [ self unwindAt: priority ]
]

{ #category : 'accessing' }
MCPToolCaller >> depth [
	"How deep the call I serve is nested in calls made from code: 1 for a client's call, 0 outside any call."

	^ depth
]

{ #category : 'private' }
MCPToolCaller >> duringRequestDo: aBlock [
	"Runs aBlock as part of the request of the call I serve, whichever process runs it: the code a call runs may run in a process of its own, which knows nothing of that request. Serving none, as part of no request."

	^ (request inject: aBlock into: [ :inner :binding | [ binding key value: binding value during: inner ] ]) value
]

{ #category : 'serving' }
MCPToolCaller >> serve: aBlock [
	"Answer what aBlock answers, the work of the call I serve, with myself as the caller of the code it runs, which thus calls tools as part of it. Nested past callDepthLimit, the call fails instead."

	depth > self class callDepthLimit ifTrue: [
			MCPCommandError
				signalErrorCode: #ToolCallsTooDeep
				message:
					('Calls made from code nest at most {1} deep, and this one would be {2} deep: code that calls the tool running it again nests without end.'
						 format: {
								 self class callDepthLimit.
								 depth })
				details: { (#callDepthLimit -> self class callDepthLimit) } asDictionary ].
	^ MCPCurrentToolCaller value: self during: aBlock
]

{ #category : 'accessing' }
MCPToolCaller >> server [

	^ server
]

{ #category : 'initialization' }
MCPToolCaller >> setServer: anMCP record: aRecord request: someBindings depth: anInteger [

	server := anMCP.
	record := aRecord.
	request := someBindings.
	depth := anInteger
]

{ #category : 'private' }
MCPToolCaller >> unwindAt: aPriority [
	"The code that called me at aPriority was stopped while the call ran. A stop runs just above that code, so as to stop what the call runs at the same priority, and unwinds the call there; the code's own frames, which its ensure blocks are, unwind at its own priority again. A process terminating it from any other priority is left at its own."

	Processor activePriority = (self class stoppingPriorityAbove: aPriority) ifTrue: [ Processor activeProcess priority: aPriority ]
]
