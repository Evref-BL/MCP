"
Abstract base for command objects that perform one image-side action through #execute.

Subclasses keep the command-specific state and implement #execute.
"
Class {
	#name : 'MCPCommand',
	#superclass : 'Object',
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'stopping' }
MCPCommand class >> commandFrameLimit [
	"How many frames from the top of a stopped process's stack are looked through for a command it waits for: the wait is among the first few, and the handlers of what the command raised run above it."

	^ 50
]

{ #category : 'testing' }
MCPCommand class >> isAbstract [

	^ self == MCPCommand
]

{ #category : 'stopping' }
MCPCommand class >> stop: aProcess endingWith: aBlock [
	"Terminate aProcess, then evaluate aBlock, in a helper at the priority stoppingPriorityFor: gives, since a process unwinds at the priority of the one terminating it. A process in a call to a library cannot be stopped without harm to the image, so it is left there until the call returns, however long that takes: another process, above the code, waits for that, so that the code goes no further than it must."

	(MCPTimeLimit isInLibraryCall: aProcess) ifFalse: [ ^ self terminate: aProcess endingWith: aBlock ].
	[
		MCPStoppingCallRunner waitUntilOutOfCalls: aProcess.
		self terminate: aProcess endingWith: aBlock ] forkAt: Processor timingPriority - 1 named: aProcess name , ' stop'
]

{ #category : 'stopping' }
MCPCommand class >> stoppingPriorityFor: aProcess [
	"The priority a stopped process begins to unwind at: its own, since its ensure blocks are its code, unless it waits for the process of a command its code called. That command may run code at the same priority, which would keep the stop from running whenever it computes, so the process then unwinds just above it until that code has stopped, and at its own priority after."

	^ (self waitsForACommand: aProcess)
		  ifTrue: [ MCPToolCaller stoppingPriorityAbove: aProcess priority ]
		  ifFalse: [ aProcess priority ]
]

{ #category : 'private' }
MCPCommand class >> terminate: aProcess endingWith: aBlock [
	"A computing process is taken off the run queue first, or a helper at its priority would wait behind it for a turn it may never get; one waiting is left waiting, since terminating it from there is what releases a critical section."

	aProcess suspendingList == (Processor waitingProcessesAt: aProcess priority) ifTrue: [ aProcess suspend ].
	[ [ aProcess terminate ] ensure: aBlock ] forkAt: (self stoppingPriorityFor: aProcess) named: aProcess name , ' stop'
]

{ #category : 'accessing' }
MCPCommand class >> userCodePriority [
	"The priority the caller's code runs at, the one a Playground, a test runner and the command line run it at: Pharo's for user code, above background work and below the image's own processes, which that code relies on running before it, finalization among them. The same at every depth, code run by code a tool runs included: what stops it runs above it."

	^ Processor userSchedulingPriority
]

{ #category : 'stopping' }
MCPCommand class >> waitsForACommand: aProcess [
	"Whether aProcess waits for the process of a command its code called, as run:at:named: waits, or handles what that process raised, within the frames a command is looked for in. Only the method's own frame counts: the process a command runs its code in starts in a block of that method, and waits for nothing there. The frame is known by its selector and class rather than its method, which developing MCP in the image may replace while a process waits in it."

	^ aProcess suspendedContext ifNil: [ false ] ifNotNil: [ :context |
			  (context stackOfSize: self commandFrameLimit) anySatisfy: [ :each |
				  each isBlockContext not and: [ each selector == #run:at:named: and: [ each methodClass == MCPCommand ] ] ] ]
]

{ #category : 'executing' }
MCPCommand >> execute [

	self subclassResponsibility
]

{ #category : 'private' }
MCPCommand >> keepingSendersDuring: aBlock [
	"Pharo rewrites the method that sends a deprecated name while the code runs, a change nobody asked for. Whoever handles the deprecation prevents it, so a process that the code forks gets a handler too."

	^ MCPKeptSenders value: true during: [ self signallingDeprecationsFirstDuring: aBlock ]
]

{ #category : 'private' }
MCPCommand >> removePackageIfEmptyNamed: aPackageName [
	"Whether the package named aPackageName was removed: only while it defines no class, and never the one Pharo keeps for classes in no package."

	aPackageName = '_UnpackagedPackage' ifTrue: [ ^ false ].
	self packageOrganizer packageNamed: aPackageName ifPresent: [ :package |
			package definedClasses ifEmpty: [
					self packageOrganizer removePackage: package.
					^ true ] ].
	^ false
]

{ #category : 'private' }
MCPCommand >> resumingEveryNotificationDuring: aBlock [
	"Runs aBlock, code a tool runs for its caller, a test or an expression, whose notifications are its own: each it leaves unhandled resumes with what the image would have done had no tool called it, and so does what the default action of a warning raises. The boundary around a call refuses a refactoring warning so that a change the tool makes stops there unless forced, and the caller's code is no change of the tool's. The one thing the image would have done that is left out is to rewrite the sender of a deprecated name."

	^ [ self keepingSendersDuring: aBlock ]
		  on: Notification , UnhandledError
		  do: [ :notification | notification mcpResume ]
]

{ #category : 'private' }
MCPCommand >> run: aBlock at: aPriority named: aString [
	"Answer what aBlock answers, run in a process of its own, named aString, at aPriority, which this process waits for. Any exception it leaves unhandled is handed to this process's handlers, the call's boundary among them, as if raised here: left unhandled in its own process, it would open a debugger, or quit a headless image, and leave the call waiting. That process waits in its handler meanwhile, so the stack they describe is still there, and this one waits for it to unwind once they are done, its ensure blocks run before the call's, as they would in one process. Pharo re-arms the handler before unwinding to it, so what an ensure block raises while the block unwinds comes back to it: the call has handled the first exception already, and the later ones end there, as they would in the call's own handler, so that the block unwinds to the end. Stopped before that process has ended, as when evaluated code calling the tool is stopped, this process stops that one too.

	When aBlock takes an argument, it gets a block to evaluate, from any process, when its own process cannot go on: this process then waits for it no longer and answers nil, and what that process raises later ends there."

	| answered ended failure left returned unwound value worker |
	ended := Semaphore new.
	answered := Semaphore new.
	unwound := Semaphore new.
	returned := false.
	left := false.
	worker := [
		          [
			          value := [
				                   aBlock cull: [
						                   left := true.
						                   ended signal.
						                   unwound signal ] ]
				                   on: Exception
				                   do: [ :exception |
						                   (left or: [ failure isNotNil ]) ifFalse: [
								                   failure := exception.
								                   ended signal.
								                   answered wait ].
						                   nil ].
			          returned := true ] ensure: [ failure ifNil: [ ended signal ] ifNotNil: [ unwound signal ] ] ]
		          forkAt: aPriority
		          named: aString.
	^ [
		  ended wait.
		  failure
			  ifNotNil: [
					  [ thisContext nextHandlerContext handleSignal: failure ] ensure: [
							  answered signal.
							  unwound wait ] ]
			  ifNil: [
					  (returned or: [ left ]) ifFalse: [
							  MCPCommandError
								  signalErrorCode: #EndedItsProcess
								  message: 'The code ended the process running it, so it has nothing to answer.'
								  details: Dictionary new ].
					  left ifFalse: [ value ] ] ] ifCurtailed: [ worker isTerminated ifFalse: [ self terminate: worker ] ]
]

{ #category : 'private' }
MCPCommand >> runForCaller: aBlock named: aString [
	"Answer what aBlock answers, code a tool runs for its caller, run as it runs anywhere else: at userCodePriority, and in the default execution environment, a call's, even when a test makes the call, whose environment would end the process with any test the code runs. Its notifications resume there, as its own. It runs in a process of its own, named aString, as run:at:named: runs a block, and may take the argument that gives one."

	^ self
		  run: [ :leaving |
				  | value |
				  DefaultExecutionEnvironment instance beActiveDuring: [
					  value := self resumingEveryNotificationDuring: [ aBlock cull: leaving ] ].
				  value ]
		  at: self class userCodePriority
		  named: aString
]

{ #category : 'private' }
MCPCommand >> terminate: aProcess [
	"Terminate aProcess, a process of mine this one waits for, as stop:endingWith: does, and wait for it to unwind: this process may run above it, as a stop raises it, while the ensure blocks of code are the code's own. One already ending is left to end."

	| unwound |
	(aProcess isTerminated or: [ aProcess isTerminating ]) ifTrue: [ ^ self ].
	unwound := Semaphore new.
	self class stop: aProcess endingWith: [ unwound signal ].
	unwound wait
]
