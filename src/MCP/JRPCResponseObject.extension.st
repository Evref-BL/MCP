Extension { #name : 'JRPCResponseObject' }

{ #category : '*MCP' }
JRPCResponseObject >> mcpWritableBy: aMessageProcessor [
	"This response, or when aMessageProcessor cannot write it, the error that answers the same request in its place. The request was handled all the same, which the error says, since a client would otherwise make it again."

	^ [
		  self beConvertedBy: aMessageProcessor.
		  self ]
		  on: Error
		  do: [ :error |
				  | errorObject |
				  errorObject := JRPCErrorObject internalError.
				  errorObject message: 'The request was handled, but its answer could not be written: ' , error mcpMessageText.
				  error return: (JRPCErrorResponseObject id: self id error: errorObject) ]
]
