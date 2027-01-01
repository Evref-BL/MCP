"
Test-only session manager that does not write the image: it records what MCPKeptSenders holds in the process that Pharo forks for a snapshot. It also stands in for the outcome of the snapshot and for the session after it.
"
Class {
	#name : 'MCPRecordingSessionManager',
	#superclass : 'SessionManager',
	#instVars : [
		'keptSenders'
	],
	#category : 'MCP-Tests-Resources-Images',
	#package : 'MCP-Tests-Resources',
	#tag : 'Images'
}

{ #category : 'accessing' }
MCPRecordingSessionManager >> currentSession [

	^ self
]

{ #category : 'private' }
MCPRecordingSessionManager >> executeDeferredStartupActions: isImageStarting [
	"The snapshot deferred nothing."

	
]

{ #category : 'testing' }
MCPRecordingSessionManager >> hasError [

	^ false
]

{ #category : 'initialization' }
MCPRecordingSessionManager >> initialize [

	super initialize.
	keptSenders := #none
]

{ #category : 'testing' }
MCPRecordingSessionManager >> isImageStarting [

	^ false
]

{ #category : 'accessing' }
MCPRecordingSessionManager >> keptSenders [
	"What MCPKeptSenders held during the snapshot, or #none before one."

	^ keptSenders
]

{ #category : 'snapshot and quit' }
MCPRecordingSessionManager >> launchSnapshot: save andQuit: quit [

	keptSenders := MCPKeptSenders value
]
