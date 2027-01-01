"
Tests the save command through MCPRecordingSaveImageCommand, whose snapshot does not write the image: a real save would write the image under test.
"
Class {
	#name : 'MCPSaveImageCommandTest',
	#superclass : 'MCPTestCase',
	#instVars : [
		'command'
	],
	#category : 'MCP-Tests-Commands',
	#package : 'MCP-Tests',
	#tag : 'Commands'
}

{ #category : 'running' }
MCPSaveImageCommandTest >> setUp [

	super setUp.
	command := MCPRecordingSaveImageCommand new
]

{ #category : 'tests' }
MCPSaveImageCommandTest >> testASaveRestartsWhatItStopped [
	"The startup actions a save defers to its caller restart the servers it stopped, MCP's listener among them, before it answers. The snapshot runs above every other process, as Pharo's does."

	command execute.
	self assert: command failure isNil.
	self assert: command snapshotPriority equals: Processor timingPriority - 1.
	self deny: command startupActionsStarting.
	self assert: command startupActionsProcess identicalTo: Processor activeProcess
]

{ #category : 'tests' }
MCPSaveImageCommandTest >> testASaveStartsProcessesThatNoToolCallMarks [
	"The snapshot starts the processes of Pharo and of the servers again. They outlive the call, in this image and in one started from the file, and their deprecations are not the call's to answer."

	MCPKeptSenders value: true during: [ command execute ].
	self assert: command keptSenders isNil
]

{ #category : 'tests' }
MCPSaveImageCommandTest >> testASaveThatFailedKeepsItsErrorAndRestartsWhatItStopped [
	"Pharo reports a failed save its own way on each version, losing the image or its listener; the command keeps the error and restarts the servers as after any save."

	command failWith: (Error new messageText: 'Unknown Error while executing snapshot primitive').
	command execute.
	self assert: command failure messageText equals: 'Unknown Error while executing snapshot primitive'.
	self deny: command startupActionsStarting
]

{ #category : 'tests' }
MCPSaveImageCommandTest >> testASnapshotThatEndsItsProcessDoesNotLeaveItsCallerWaiting [

	command endItsProcess.
	command execute.
	self assert: command failure isNil.
	self deny: command startupActionsStarting
]

{ #category : 'tests' }
MCPSaveImageCommandTest >> testAnImageStartedFromTheFileIsToldItStarts [
	"An image started from the saved file resumes in the command, in a session of its own, and its startup actions are told the image is starting."

	command startANewSession.
	command execute.
	self deny: (command hasNoStartupActionsAfter: 5).
	self assert: command startupActionsStarting
]

{ #category : 'tests' }
MCPSaveImageCommandTest >> testAnImageStartedFromTheFileStartsApartFromTheCall [
	"The handlers of the call that asked for the save would take an error of the startup for one of the call, and nothing would say that the image is half started."

	command startANewSession.
	MCPKeptSenders value: true during: [ command execute ].
	self deny: (command hasNoStartupActionsAfter: 5).
	self deny: command startupActionsProcess identicalTo: Processor activeProcess.
	self assert: command startupActionsKeptSenders isNil
]
