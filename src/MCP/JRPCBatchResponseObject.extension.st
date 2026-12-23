Extension { #name : 'JRPCBatchResponseObject' }

{ #category : '*MCP' }
JRPCBatchResponseObject >> mcpWritableBy: aMessageProcessor [
	"The other responses of the batch stay as they are."

	^ self class new responses: (self responses collect: [ :each | each mcpWritableBy: aMessageProcessor ])
]
