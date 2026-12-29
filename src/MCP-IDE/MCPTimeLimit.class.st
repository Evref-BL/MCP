"
Runs a block for some milliseconds at most, in the process that asks for it, as Pharo's valueWithinMilliseconds:onTimeout: does, but interrupts that process only where it can be.

A process in a call to a library is held there by the VM while a callback of that library runs. An exception signalled in it then rewrites the stack the call returns to, and the VM crashes on the return. A process that waits for a call run by a worker thread is no better: unwinding it frees what that thread still uses. So the limit waits until the call returns, and interrupts the process then. When the call has not returned after the patience given, the limit says so once, by a block that runs in the limit's own process, above every other code, and goes on waiting.

A call without a callback keeps the whole VM, so no code runs until it returns, this limit's included.

	(MCPTimeLimit milliseconds: 100 patience: 1000)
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
		'isDone'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'testing' }
MCPTimeLimit class >> isHeld: aProcess [
	"Whether aProcess is where no exception should be signalled in it: suspended, as the VM leaves a process whose call to a library runs a callback, waiting for a call that a worker thread runs, or under the lock of the symbol table, which it would still hold while the exception is handled. A process that suspended itself looks the same, and would not wake for an exception either."

	aProcess isSuspended ifTrue: [ ^ true ].
	^ aProcess suspendedContext ifNil: [ false ] ifNotNil: [ :context |
			  ((context stackOfSize: 2) anySatisfy: [ :each | each method == (TFExternalAsyncCall >> #doExecuteOn:) ]) or: [
				  MCPSymbolTableLock isHeldIn: context ] ]
]

{ #category : 'instance creation' }
MCPTimeLimit class >> milliseconds: anInteger patience: anotherInteger [
	"A limit of anInteger milliseconds, which gives a call to a library anotherInteger more to return before it says the process is held."

	^ self new initializeMilliseconds: anInteger patience: anotherInteger
]

{ #category : 'initialization' }
MCPTimeLimit >> initializeMilliseconds: anInteger patience: anotherInteger [

	milliseconds := anInteger.
	patience := anotherInteger.
	isDone := false
]

{ #category : 'private' }
MCPTimeLimit >> interrupt: aProcess onHeld: heldBlock [
	"Signal the timeout in aProcess once it can be, unless its block ended first. A process held longer than the patience is looked at less often after that, since its call may never return."

	| hasSaidSo pause start |
	hasSaidSo := false.
	pause := 10.
	start := Time millisecondClockValue.
	[ isDone or: [ aProcess isTerminated ] ] whileFalse: [
			(self class isHeld: aProcess) ifFalse: [
					^ aProcess signalException: (TimedOut new
							   tag: self;
							   yourself) ].
			(hasSaidSo not and: [ (Time millisecondsSince: start) >= patience ]) ifTrue: [
					hasSaidSo := true.
					pause := 200.
					heldBlock value ].
			(Delay forMilliseconds: pause) wait ]
]

{ #category : 'evaluating' }
MCPTimeLimit >> value: aBlock onTimeout: timeoutBlock onHeld: heldBlock [
	"Answer what aBlock answers, or what timeoutBlock does when the limit stopped it. The process that watches runs above all but the timing process, so nothing the block forks keeps it from its turn, and the block's process cannot move between the look at it and the exception."

	| done process |
	milliseconds <= 0 ifTrue: [ ^ timeoutBlock value ].
	process := Processor activeProcess.
	done := Semaphore new.
	[ (done waitTimeoutMilliseconds: milliseconds) ifTrue: [ self interrupt: process onHeld: heldBlock ] ]
		forkAt: Processor timingPriority - 1
		named: 'MCP time limit'.
	^ [
		  aBlock ensure: [
				  isDone := true.
				  done signal ] ]
		  on: TimedOut
		  do: [ :timeout |
				  timeout tag == self
					  ifTrue: [ timeoutBlock value ]
					  ifFalse: [ timeout pass ] ]
]
