"
Test-only save command that does not write the image: its snapshot answers the outcome it was given, may replace the session as an image started from the saved file has a new one, and records the priority it ran at, what MCPKeptSenders held, and what the startup actions it runs afterwards were told, with the process they ran in.
"
Class {
	#name : 'MCPRecordingSaveImageCommand',
	#superclass : 'MCPSaveImageCommand',
	#instVars : [
		'outcome',
		'session',
		'sessionAfterSnapshot',
		'snapshotPriority',
		'startupActionsStarting',
		'startupActionsProcess',
		'startupActionsKeptSenders',
		'startupActionsRun',
		'keptSenders'
	],
	#category : 'MCP-Tests-Resources-Images',
	#package : 'MCP-Tests-Resources',
	#tag : 'Images'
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

	startupActionsStarting := isImageStarting.
	startupActionsProcess := Processor activeProcess.
	startupActionsKeptSenders := MCPKeptSenders value.
	startupActionsRun signal
]

{ #category : 'initialization' }
MCPRecordingSaveImageCommand >> failWith: anError [
	"The snapshot answers anError, as one that did not write the file does."

	outcome := anError
]

{ #category : 'waiting' }
MCPRecordingSaveImageCommand >> hasNoStartupActionsAfter: seconds [
	"Wait for the startup actions, which an image started from the file runs in a process of their own, and answer whether none ran by then."

	^ startupActionsRun waitTimeoutSeconds: seconds
]

{ #category : 'initialization' }
MCPRecordingSaveImageCommand >> initialize [

	super initialize.
	session := Object new.
	keptSenders := #none.
	startupActionsKeptSenders := #none.
	startupActionsRun := Semaphore new
]

{ #category : 'accessing' }
MCPRecordingSaveImageCommand >> keptSenders [
	"What MCPKeptSenders held during the snapshot, or #none before one."

	^ keptSenders
]

{ #category : 'private' }
MCPRecordingSaveImageCommand >> snapshot [

	snapshotPriority := Processor activePriority.
	keptSenders := MCPKeptSenders value.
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
MCPRecordingSaveImageCommand >> startupActionsKeptSenders [
	"What MCPKeptSenders held during the startup actions, or #none before them."

	^ startupActionsKeptSenders
]

{ #category : 'accessing' }
MCPRecordingSaveImageCommand >> startupActionsProcess [
	"The process the startup actions ran in, nil when none ran."

	^ startupActionsProcess
]

{ #category : 'accessing' }
MCPRecordingSaveImageCommand >> startupActionsStarting [
	"What the startup actions run after the snapshot were told about the image starting, nil when none ran."

	^ startupActionsStarting
]
