"
Runs the calls to libraries that the VM's own thread runs, while a process in such a call is to be stopped, and lets that process begin no other call.

A process cannot be stopped in a call to a library, and code that makes one short call after another is outside of them for some microseconds at a time. Looking at it now and then may never find it there. So as long as a stop waits, Pharo's one runner of these calls is an instance of this class. The next call of the process then suspends it before the library is entered, and says so to the one that waits. The calls of other processes run as ever, and the runner is of its own class again once no stop waits.

A call that a worker thread runs needs none of this. The process waits for it on a semaphore, so the one that stops the process takes its place there.

	MCPStoppingCallRunner waitUntilOutOfCalls: aProcess
"
Class {
	#name : 'MCPStoppingCallRunner',
	#superclass : 'TFSameThreadRunner',
	#classInstVars : [
		'stops'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'private' }
MCPStoppingCallRunner class >> addStop: aStop [

	stops := self stops copyWith: aStop.
	self adoptInstance: TFSameThreadRunner uniqueInstance
]

{ #category : 'stopping' }
MCPStoppingCallRunner class >> holdIfStopped: aProcess [
	"Suspend aProcess, the active one, when a stop waits for it."

	self stops detect: [ :each | each key == aProcess ] ifFound: [ :stop |
			stop value signal.
			aProcess suspend ]
]

{ #category : 'private' }
MCPStoppingCallRunner class >> removeStop: aStop [

	stops := self stops copyWithout: aStop.
	stops ifEmpty: [ TFSameThreadRunner adoptInstance: TFSameThreadRunner uniqueInstance ]
]

{ #category : 'accessing' }
MCPStoppingCallRunner class >> stops [
	"The processes to stop, each with the semaphore that says it began another call. The array is replaced, never changed, since a process reads it while a stop above it may add its own."

	^ stops ifNil: [ #(  ) ]
]

{ #category : 'stopping' }
MCPStoppingCallRunner class >> waitUntilOutOfCalls: aProcess [
	"Return once aProcess is in no call to a library, so that it can be terminated. The sender runs above aProcess, and terminates it before it waits for anything, or the code would go on. A call of a worker is waited for in the place of aProcess, which stays suspended where it waited. After any other call, aProcess runs on until it is seen outside of one, a few milliseconds later at most, or until it begins the next."

	| began stop |
	began := Semaphore new.
	stop := aProcess -> began.
	self addStop: stop.
	[
		[ MCPTimeLimit isInLibraryCall: aProcess ] whileTrue: [
				(self workerSemaphoreOf: aProcess) ifNotNil: [ :returned |
						aProcess suspend.
						returned wait.
						^ self ].
				began waitTimeoutSeconds: 1 / 100 ] ] ensure: [ self removeStop: stop ]
]

{ #category : 'private' }
MCPStoppingCallRunner class >> workerSemaphoreOf: aProcess [
	"The semaphore on which aProcess waits for a worker thread to end its call, or nil when it waits for none there."

	(aProcess suspendedContext stackOfSize: 2)
		detect: [ :each | each method == (TFExternalAsyncCall >> #doExecuteOn:) ]
		ifFound: [ :context |
				| semaphore |
				semaphore := context receiver semaphore.
				semaphore == aProcess suspendingList ifTrue: [ ^ semaphore ] ].
	^ nil
]

{ #category : 'executing' }
MCPStoppingCallRunner >> invokeFunction: aFunction withArguments: aCollection [
	"The class is named rather than asked for: a process can lose its turn here, and the runner has Pharo's own class again when the last stop ends meanwhile."

	MCPStoppingCallRunner holdIfStopped: Processor activeProcess.
	^ super invokeFunction: aFunction withArguments: aCollection
]

{ #category : 'private' }
MCPStoppingCallRunner >> primitivePerformWorkerCall: aFunction withArguments: anArray withReturnHolder: aReturnHolder usingSemaphore: anInteger [
	"TFRunner leaves this to its subclasses, but the one that runs the calls of the VM's own thread does not define it, and nothing sends it."

	^ self shouldNotImplement
]
