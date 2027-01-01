"
Test fixture server that keeps every socket a listening attempt created, so a test can check that a failed attempt destroyed its own socket instead of leaking it. It retries a failed bind sooner than the server does, so a test that frees the port sees it bound soon after. It also runs an action in the middle of a start, which no test could time otherwise, and fails to release its socket when a test asks for that, as a Zinc whose load is not finished does.
"
Class {
	#name : 'MCPSocketRecordingTestServer',
	#superclass : 'MCPSocketSafeZnServer',
	#instVars : [
		'createdSockets',
		'startAction',
		'releaseError'
	],
	#category : 'MCP-Tests-Resources-Servers',
	#package : 'MCP-Tests-Resources',
	#tag : 'Servers'
}

{ #category : 'accessing' }
MCPSocketRecordingTestServer >> createdSockets [

	^ createdSockets ifNil: [ createdSockets := OrderedCollection new ]
]

{ #category : 'accessing' }
MCPSocketRecordingTestServer >> failToReleaseWith: anError [

	releaseError := anError
]

{ #category : 'accessing' }
MCPSocketRecordingTestServer >> inTheMiddleOfAStart: aBlock [
	"Run aBlock once, in the next start, when the listener runs and the socket poller does not."

	startAction := aBlock
]

{ #category : 'private' }
MCPSocketRecordingTestServer >> initialSocketRestartDelayMilliseconds [

	^ 20
]

{ #category : 'private' }
MCPSocketRecordingTestServer >> newProcess: aBlock at: aPriority named: aString [
	"The listener is made first, so there is one when the socket poller is made."

	(process isNotNil and: [ startAction isNotNil ]) ifTrue: [
			| action |
			action := startAction.
			startAction := nil.
			action value ].
	^ super newProcess: aBlock at: aPriority named: aString
]

{ #category : 'private' }
MCPSocketRecordingTestServer >> newServerSocket [

	| socket |
	socket := super newServerSocket.
	self createdSockets add: socket.
	^ socket
]

{ #category : 'private' }
MCPSocketRecordingTestServer >> releaseServerSocket [

	releaseError ifNotNil: [ releaseError signal ].
	super releaseServerSocket
]
