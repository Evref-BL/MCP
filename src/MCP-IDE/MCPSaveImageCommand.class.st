"
Saves the image where it is, without quitting, as SessionManager>>snapshot:andQuit: does, and keeps the error of a save that failed rather than report it as Pharo does, which differs by version and loses the image or its listener. Headless, Pharo 9 and 10 fail in the process that saves, whose default action quits the image; 11 to 13 request a debugger, which becomes a notification and lets the save return as though it had written the file; from 14 on, the save signals an unhandled error before the startup actions that follow it.

Those startup actions, which the save defers to its caller, restart the servers it stopped, MCP's listener among them. In the image that saves, they run here once the snapshot is over, whether it wrote the file or not. In an image started from the file, they run in a process of their own, and what the caller does after the save may run before them.
"
Class {
	#name : 'MCPSaveImageCommand',
	#superclass : 'MCPCommand',
	#instVars : [
		'failure'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'restarting' }
MCPSaveImageCommand class >> restartWhatASaveStopped [
	"Run the startup actions SessionManager>>snapshot:andQuit: defers to its caller, which an exception unwinding out of it skips: they restart the servers the save stopped, MCP's listener among them. The image did not start, since the process is still the one that asked for the save."

	self new executeDeferredStartupActions: false
]

{ #category : 'private' }
MCPSaveImageCommand >> currentSession [

	^ SessionManager default currentSession
]

{ #category : 'executing' }
MCPSaveImageCommand >> execute [
	"The snapshot runs in a process above every other, as Pharo's does, so that an image started from the file starts cleanly, and the startup actions run in this one once it is over, however it ended. An image started from the file has a new session, and starts apart from this process. The snapshot runs without what a tool call sets for its senders, because the processes it starts again outlive the call."

	| done session |
	session := self currentSession.
	done := Semaphore new.
	MCPKeptSenders
		value: nil
		during: [ [ [ failure := self snapshot ] ensure: [ done signal ] ] forkAt: Processor timingPriority - 1 ].
	done wait.
	self currentSession == session
		ifTrue: [ self executeDeferredStartupActions: false ]
		ifFalse: [ self startImage ]
]

{ #category : 'private' }
MCPSaveImageCommand >> executeDeferredStartupActions: isImageStarting [
	"Run what the session's startup deferred to whoever asked for the save. Each action is removed as it runs, so a second run runs only what the first left."

	self currentSession executeDeferredStartupActions: isImageStarting
]

{ #category : 'accessing' }
MCPSaveImageCommand >> failure [
	"The error of a save that did not write the file, nil once one did."

	^ failure
]

{ #category : 'private' }
MCPSaveImageCommand >> snapshot [
	"Write the image to its file, and answer the error of a save that failed, or nil. Pharo 9 and 10 answer whether the image is starting and signal its failure; later versions answer the operation, which keeps it."

	| snapshot |
	snapshot := [ SessionManager default launchSnapshot: true andQuit: false ]
		            on: Error
		            do: [ :error | ^ error ].
	^ (snapshot isKindOf: Boolean) ifFalse: [ snapshot error ]
]

{ #category : 'private' }
MCPSaveImageCommand >> startImage [
	"Run the startup actions of an image started from the file in a process of their own, as nobody waits for the save there. In this one, the handlers of the call that asked for it would take an error of theirs for one of the call, and leave the image half started without a word. In their own, Pharo reports it as at any start."

	MCPKeptSenders value: nil during: [ [ self executeDeferredStartupActions: true ] forkAt: Processor userSchedulingPriority ]
]
