"
Runs a block for some milliseconds at most, in the process that asks for it, as Pharo's valueWithinMilliseconds:onTimeout: does, but interrupts that process only where it can be.

A process in a call to a library is held there by the VM while a callback of that library runs. An exception signalled in it then rewrites the stack the call returns to, and the VM crashes on the return. A process that waits for a call run by a worker thread is no better: unwinding it frees what that thread still uses. So the limit waits until the call returns, and interrupts the process then. When the call has not returned after the patience given, the limit says so once, by a block that runs in the limit's own process, above every other code, and goes on waiting.

The interrupted block still runs its ensure: blocks, such as the tearDown of a test, and these can call a library or hang too. So the limit watches the process until the block has ended, in the same way, and interrupts it again each time these took the time given for unwinding.

A call without a callback keeps the whole VM, so no code runs until it returns, this limit's included.

	(MCPTimeLimit milliseconds: 100 unwinding: 1000 patience: 5000)
		value: [ 10 seconds wait ]
		onTimeout: [ #late ]
		onHeld: [ #held ]

"
Class {
	#name : 'MCPTimeLimit',
	#superclass : 'Object',
	#instVars : [
		'milliseconds',
		'patience',
		'isDone',
		'unwindingMilliseconds',
		'hasInterruptedAgain'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'testing' }
MCPTimeLimit class >> isHeld: aProcess [
	"Whether aProcess is where no exception should be signalled in it: suspended, as the VM leaves a process whose call to a library runs a callback, waiting for a call that a worker thread runs, or under the lock of the symbol table, which it would still hold while the exception is handled. A process that suspended itself looks the same, and would not wake for an exception either."

	^ aProcess isSuspended or: [
			  (self isInLibraryCall: aProcess) or: [
				  aProcess suspendedContext ifNil: [ false ] ifNotNil: [ :context | MCPSymbolTableLock isHeldIn: context ] ] ]
]

{ #category : 'testing' }
MCPTimeLimit class >> isInLibraryCall: aProcess [
	"Whether aProcess is in a call to a library: one the VM's own thread runs, seen only while a callback of the library runs, or one that a worker thread runs. A process can be stopped neither in the first, since the call then returns to a stack that is gone and the VM crashes, nor in the second, since unwinding frees what that thread still uses. The VM suspends a process in the first, so one that waits for its turn has not entered the library yet, or is back from it. Unlike isHeld:, this is false for a process that suspended itself, which can be stopped."

	^ aProcess suspendedContext ifNil: [ false ] ifNotNil: [ :context |
			  (context stackOfSize: 2) anySatisfy: [ :each |
					  (each method == (TFSameThreadRunner >> #invokeFunction:withArguments:) and: [ aProcess suspendingList isNil ]) or: [
						  each method == (TFExternalAsyncCall >> #doExecuteOn:) ] ] ]
]

{ #category : 'instance creation' }
MCPTimeLimit class >> milliseconds: anInteger unwinding: unwindingInteger patience: patienceInteger [
	"A limit of anInteger milliseconds. An interrupted block has unwindingInteger more for its ensure: blocks, and a call to a library patienceInteger more to return before the limit says the process is held."

	^ self new initializeMilliseconds: anInteger unwinding: unwindingInteger patience: patienceInteger
]

{ #category : 'testing' }
MCPTimeLimit >> hasInterruptedAgain [
	"Whether the block ran on so long after it was interrupted that it was interrupted again. A block that handles the timeout itself is known by this only."

	^ hasInterruptedAgain
]

{ #category : 'initialization' }
MCPTimeLimit >> initializeMilliseconds: anInteger unwinding: unwindingInteger patience: patienceInteger [

	milliseconds := anInteger.
	unwindingMilliseconds := unwindingInteger.
	patience := patienceInteger.
	isDone := false.
	hasInterruptedAgain := false
]

{ #category : 'private' }
MCPTimeLimit >> interrupt: aProcess onHeld: heldBlock [
	"Signal the timeout in aProcess once it can be, then watch it until its block has ended, and signal again each time what it still runs outlasts the time for unwinding. That is what SUnit signals in a test that takes too long, since the handlers of the timeout are already at work. A process held once the patience is over is looked at less often after that, since its call may never return."

	| hasInterrupted hasSaidSo nextSignal pause start |
	hasInterrupted := false.
	hasSaidSo := false.
	pause := 10.
	start := Time millisecondClockValue.
	nextSignal := start.
	[ isDone or: [ aProcess isTerminated ] ] whileFalse: [
			| now |
			now := Time millisecondClockValue.
			(self class isHeld: aProcess)
				ifTrue: [
						(hasSaidSo not and: [ now - start >= patience ]) ifTrue: [
								hasSaidSo := true.
								pause := 200.
								heldBlock value ] ]
				ifFalse: [
						now >= nextSignal ifTrue: [
								hasInterruptedAgain := hasInterrupted.
								aProcess signalException: ((hasInterrupted
										  ifTrue: [ TestTookTooMuchTime ]
										  ifFalse: [ TimedOut ]) new
										 tag: self;
										 yourself).
								hasInterrupted := true.
								nextSignal := now + unwindingMilliseconds ] ].
			(Delay forMilliseconds: pause) wait ]
]

{ #category : 'evaluating' }
MCPTimeLimit >> value: aBlock onTimeout: timeoutBlock onHeld: heldBlock [
	"Answer what aBlock answers, or what timeoutBlock does when the limit stopped it, and nil when the limit stopped its unwinding too. The process that watches runs above all but the timing process, so nothing the block forks keeps it from its turn, and the block's process cannot move between the look at it and the exception."

	| done process |
	milliseconds <= 0 ifTrue: [ ^ timeoutBlock value ].
	process := Processor activeProcess.
	done := Semaphore new.
	"Every supported Pharo has this wait, and not the one in milliseconds."
	[ (done waitTimeoutSeconds: milliseconds / 1000) ifTrue: [ self interrupt: process onHeld: heldBlock ] ]
		forkAt: Processor timingPriority - 1
		named: 'MCP time limit'.
	^ [
		  [
			  aBlock ensure: [
					  isDone := true.
					  done signal ] ]
			  on: TimedOut
			  do: [ :timeout |
					  timeout tag == self
						  ifTrue: [ timeoutBlock value ]
						  ifFalse: [ timeout pass ] ] ]
		  on: TestTookTooMuchTime
		  do: [ :late |
				  late tag == self
					  ifTrue: [ nil ]
					  ifFalse: [ late pass ] ]
]
