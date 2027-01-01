"
Test fixture MCP subclass used to verify inherited JSON-RPC handler registration and subclass handler overrides.
"
Class {
	#name : 'MCPSubclassHandlerTestServer',
	#superclass : 'MCP',
	#category : 'MCP-Tests-Resources-Servers',
	#package : 'MCP-Tests-Resources',
	#tag : 'Servers'
}

{ #category : 'rpc' }
MCPSubclassHandlerTestServer >> rpcPing [

	<jrpc: #ping>
	^ { (#source -> 'subclass') } asDictionary
]
