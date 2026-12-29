"
Runs the rules of critique_run for one call, and stops before the caller stops waiting.

Calls run their rules one after another, in the order they came: together they would each take as many times longer as there are calls, and all miss their time limit. The rules share the syntax trees that Pharo keeps too.

The rules run in a process of their own, at the priority of a caller's code, so that the image takes and answers other calls meanwhile. That process looks between two steps of the run whether the time is over, or the client has closed its connection. The time counts from the arrival of the call, its wait for the other calls included. A step that goes on long after the limit is stopped by MCPTimeLimit, which leaves a call to a library to end first.

A run that I stop goes on in the next call that asks for it.

	(MCPCritiqueCommand milliseconds: 50000)
		runFrom: [ aCritiqueRun ] until: [ :run | run hits size > 20 ];
		execute
"
Class {
	#name : 'MCPCritiqueCommand',
	#superclass : 'MCPCommand',
	#instVars : [
		'runBlock',
		'enoughBlock',
		'milliseconds',
		'deadline',
		'connection',
		'lastLook',
		'clientHasLeft'
	],
	#classInstVars : [
		'line'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'taking turns' }
MCPCritiqueCommand class >> isFirst: aCommand [

	^ line first == aCommand
]

{ #category : 'taking turns' }
MCPCritiqueCommand class >> join: aCommand [
	"Pharo gives the processor to another process at any time, so the line changes only where no other can run."

	[ line := (line ifNil: [ #(  ) ]) copyWith: aCommand ] valueUnpreemptively
]

{ #category : 'taking turns' }
MCPCritiqueCommand class >> leave: aCommand [

	[ line := line copyWithout: aCommand ] valueUnpreemptively
]

{ #category : 'instance creation' }
MCPCritiqueCommand class >> milliseconds: anInteger [
	"For a call that arrives now, and has to be answered in this time."

	^ self new initializeMilliseconds: anInteger
]

{ #category : 'accessing' }
MCPCritiqueCommand class >> processName [

	^ 'critique_run'
]

{ #category : 'private' }
MCPCritiqueCommand >> advance: aRun [

	self
		run: [ :leaving |
			self resumingEveryNotificationDuring: [ MCPAgentCritiquing value: true during: [ self advance: aRun leaving: leaving ] ] ]
		at: self class userCodePriority
		named: self class processName
]

{ #category : 'private' }
MCPCritiqueCommand >> advance: aRun leaving: leavingBlock [
	"A run held in a call to a library is left there, and no call goes on with it."

	(MCPTimeLimit milliseconds: self remainingMilliseconds + self stepMilliseconds unwinding: 1000 patience: 2000)
		value: [
				[ aRun isComplete or: [ enoughBlock value: aRun ] ] whileFalse: [
						self hasToStop ifTrue: [ ^ aRun noteStopped ].
						aRun step ] ]
		onTimeout: [ aRun noteStuck ]
		onHeld: [
				aRun noteStuck.
				aRun hits outdate.
				leavingBlock value ]
]

{ #category : 'executing' }
MCPCritiqueCommand >> execute [
	"Answer the run, stopped, with enough hits or complete. A run that fails is not gone on with."

	^ self inTurnDo: [
			  | run |
			  run := runBlock value.
			  [ self advance: run ] ifCurtailed: [ run hits outdate ].
			  run forgetTrees.
			  run ]
]

{ #category : 'testing' }
MCPCritiqueCommand >> hasToStop [
	"Whether the time is over, or nobody waits for the answer any more. The connection is not looked at before every step."

	| now |
	now := Time microsecondClockValue.
	now >= deadline ifTrue: [ ^ true ].
	now - lastLook < 100000 ifTrue: [ ^ clientHasLeft ].
	lastLook := now.
	^ clientHasLeft := MCPCurrentConnection hasClientLeft: connection
]

{ #category : 'private' }
MCPCritiqueCommand >> inTurnDo: aBlock [
	"Answer what aBlock answers, evaluated once every call that came before has ended."

	^ [
		  self class join: self.
		  self waitForTurn.
		  aBlock value ] ensure: [ self class leave: self ]
]

{ #category : 'initialization' }
MCPCritiqueCommand >> initializeMilliseconds: anInteger [

	milliseconds := anInteger.
	deadline := Time microsecondClockValue + (anInteger * 1000).
	connection := MCPCurrentConnection value.
	clientHasLeft := false.
	lastLook := 0
]

{ #category : 'private' }
MCPCritiqueCommand >> remainingMilliseconds [

	^ deadline - Time microsecondClockValue // 1000 max: 0
]

{ #category : 'initialization' }
MCPCritiqueCommand >> runFrom: aBlock until: anotherBlock [
	"aBlock answers the run to go on with, once it is this call's turn. anotherBlock says of the run whether it has what the call needs before it is complete."

	runBlock := aBlock.
	enoughBlock := anotherBlock
]

{ #category : 'private' }
MCPCritiqueCommand >> signalNoTurn [

	MCPCommandError
		signalErrorCode: #CritiqueRunBusy
		message:
			('Other critique_run calls came first and took the whole time limit of {1} s, so no rule ran for this one. Call it again.'
				 format: { (milliseconds / 1000) rounded })
		details: Dictionary new
]

{ #category : 'private' }
MCPCritiqueCommand >> stepMilliseconds [
	"How much longer than the limit the last step may take, one rule on one entity. Most take far less than a millisecond."

	^ 3000
]

{ #category : 'private' }
MCPCritiqueCommand >> waitForTurn [

	[ self class isFirst: self ] whileFalse: [
			self hasToStop ifTrue: [ self signalNoTurn ].
			(Delay forMilliseconds: 20) wait ]
]
