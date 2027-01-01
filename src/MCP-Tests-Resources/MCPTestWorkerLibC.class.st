"
The C library, whose functions a worker thread runs, so that the process that calls one waits on a semaphore while the image goes on.
"
Class {
	#name : 'MCPTestWorkerLibC',
	#superclass : 'LibC',
	#category : 'MCP-Tests-Resources-Repositories',
	#package : 'MCP-Tests-Resources',
	#tag : 'Repositories'
}

{ #category : 'accessing' }
MCPTestWorkerLibC >> runner [

	^ TFWorker default
]
