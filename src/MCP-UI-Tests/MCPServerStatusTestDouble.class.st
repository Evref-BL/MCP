"
A running server as the presenters that show a server's status see it, which listens or not as a test asks. A real one that runs without listening takes a socket that died.
"
Class {
	#name : 'MCPServerStatusTestDouble',
	#superclass : 'Object',
	#instVars : [
		'port',
		'listening'
	],
	#category : 'MCP-UI-Tests-Support',
	#package : 'MCP-UI-Tests',
	#tag : 'Support'
}

{ #category : 'instance creation' }
MCPServerStatusTestDouble class >> port: aPortNumber listening: aBoolean [

	^ self new
		  setPort: aPortNumber listening: aBoolean;
		  yourself
]

{ #category : 'testing' }
MCPServerStatusTestDouble >> isListening [

	^ listening
]

{ #category : 'testing' }
MCPServerStatusTestDouble >> isRunning [

	^ true
]

{ #category : 'accessing' }
MCPServerStatusTestDouble >> port [

	^ port
]

{ #category : 'initialization' }
MCPServerStatusTestDouble >> setPort: aPortNumber listening: aBoolean [

	port := aPortNumber.
	listening := aBoolean
]
