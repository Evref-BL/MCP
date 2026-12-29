"
The connection of the request this process serves, nil outside one: the stream Zinc reads the request from and writes the response to.

A call that takes long asks whether its client still waits. The client of a call it gave up closes the connection, and nobody reads the answer then. The code of a call can run in another process, where this variable has no value, so the call reads it before it starts that process:

	connection := MCPCurrentConnection value.
	MCPCurrentConnection hasClientLeft: connection
"
Class {
	#name : 'MCPCurrentConnection',
	#superclass : 'DynamicVariable',
	#category : 'MCP-Transport',
	#package : 'MCP',
	#tag : 'Transport'
}

{ #category : 'testing' }
MCPCurrentConnection class >> hasClientLeft: aStreamOrNil [
	"Whether the client closed the connection of the stream, or the connection is no longer valid, as after the image started again. Without a stream there is no connection to look at, so nobody has left. The machine notices the end of a connection only when it looks for data on it."

	| socket |
	aStreamOrNil ifNil: [ ^ false ].
	^ [
		  socket := aStreamOrNil socket.
		  socket isNil or: [ socket isValid not or: [ socket dataAvailable not and: [ socket isConnected not ] ] ] ]
		  on: Error
		  do: [ true ]
]
