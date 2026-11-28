"
Test-only save command that does not write the image: its snapshot answers the outcome it was given, may replace the session as an image started from the saved file has a new one, and records the priority it ran at and what the startup actions it runs afterwards were told.
"
Class {
	#name : 'MCPRecordingSaveImageCommand',
	#superclass : 'MCPSaveImageCommand',
	#instVars : [
		'outcome',
		'session',
		'sessionAfterSnapshot',
		'snapshotPriority',
		'startupActionsStarting'
	],
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests-Resources'
}

{ #category : 'private' }
MCPRecordingSaveImageCommand >> currentSession [

	^ session
]

{ #category : 'initialization' }
MCPRecordingSaveImageCommand >> endItsProcess [
	"The snapshot ends the process it runs in."

	outcome := #endsItsProcess
]

{ #category : 'private' }
MCPRecordingSaveImageCommand >> executeDeferredStartupActions: isImageStarting [

	startupActionsStarting := isImageStarting
]

{ #category : 'initialization' }
MCPRecordingSaveImageCommand >> failWith: anError [
	"The snapshot answers anError, as one that did not write the file does."

	outcome := anError
]

{ #category : 'initialization' }
MCPRecordingSaveImageCommand >> initialize [

	super initialize.
	session := Object new
]

{ #category : 'private' }
MCPRecordingSaveImageCommand >> snapshot [

	snapshotPriority := Processor activePriority.
	sessionAfterSnapshot ifNotNil: [ :newSession | session := newSession ].
	outcome == #endsItsProcess ifTrue: [ Processor activeProcess terminate ].
	^ outcome
]

{ #category : 'accessing' }
MCPRecordingSaveImageCommand >> snapshotPriority [

	^ snapshotPriority
]

{ #category : 'initialization' }
MCPRecordingSaveImageCommand >> startANewSession [
	"The snapshot ends in a new session, as in an image started from the saved file."

	sessionAfterSnapshot := Object new
]

{ #category : 'accessing' }
MCPRecordingSaveImageCommand >> startupActionsStarting [
	"What the startup actions run after the snapshot were told about the image starting, nil when none ran."

	^ startupActionsStarting
]
