"
Tests what every command does with the caller's code it runs: where it runs it, and how what it raises reaches the call.
"
Class {
	#name : 'MCPCommandTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Commands',
	#package : 'MCP-Tests',
	#tag : 'Commands'
}

{ #category : 'private' }
MCPCommandTest >> divideByZero [

	^ 1 / 0
]

{ #category : 'tests' }
MCPCommandTest >> testACallThatLeavesItsProcessWaitsForItNoLonger [
	"The call answers at once, and what its process raises later ends there: it is no error of the call, and opens no debugger."

	| answer ended gate |
	self timeLimit: 10 seconds.
	gate := Semaphore new.
	ended := Semaphore new.
	answer := MCPCommand new
		          runForCaller: [ :leaving |
				          leaving value.
				          gate wait.
				          [ self divideByZero ] ensure: [ ended signal ] ]
		          named: 'mcp-command-probe'.
	self assert: answer isNil.
	gate signal.
	ended wait
]

{ #category : 'tests' }
MCPCommandTest >> testALibraryCallThatBeganBeforeTheLastStopEndedGoesOn [
	"A process can lose its turn as it enters the method that looks out for the process to stop. When the last stop ends then, the runner has its own class again before that method goes on."

	| absolute method |
	absolute := TFExternalFunction
		            name: 'abs'
		            moduleName: LibC uniqueInstance libraryName
		            definition: (TFFunctionDefinition parameterTypes: { TFBasicType sint32 } returnType: TFBasicType sint32).
	method := MCPStoppingCallRunner >> #invokeFunction:withArguments:.
	self
		assert: (method valueWithReceiver: TFSameThreadRunner uniqueInstance arguments: {
					 absolute.
					 #( -3 ) })
		equals: 3
]

{ #category : 'tests' }
MCPCommandTest >> testAStopLeavesTheLibraryCallsOfOtherProcessesAlone [
	"While a stop waits for a library call to return, Pharo's one runner of such calls looks out for the process to stop. It runs the calls of the others, and is as it was once the stop is over."

	| entered runner stopped target |
	self timeLimit: 30 seconds.
	target := self classNamed: 'MCPToolRunTestsHeldTarget'.
	runner := TFSameThreadRunner uniqueInstance.
	entered := Semaphore new.
	stopped := Semaphore new.
	target shutGateDuring: [
			| code hasCalledBack |
			code := [
				        [
					        target new sortCallingBack: [
							        entered signal.
							        target waitAtGate ].
					        60 seconds wait ] ensure: [ target noteEnd ] ] forkAt: Processor userSchedulingPriority named: 'mcp-command-probe'.
			entered wait.
			MCPCommand stop: code endingWith: [ stopped signal ].
			(Delay forMilliseconds: 50) wait.
			self assert: runner class equals: MCPStoppingCallRunner.
			hasCalledBack := false.
			target new sortCallingBack: [ hasCalledBack := true ].
			self assert: hasCalledBack.
			self deny: code isTerminated.
			self assert: target openGate description: 'The code was not stopped once its call returned.' ].
	self deny: (stopped waitTimeoutSeconds: 10).
	self assert: runner class equals: TFSameThreadRunner
]

{ #category : 'tests' }
MCPCommandTest >> testAStopRunsAboveOnlyAProcessWaitingForACommand [
	"Code waiting for a command's process, which may run code at its priority, is stopped from just above it; code that waits for none, a command's own process included, from its own priority, where its ensure blocks belong."

	| deadline gate named outer |
	self timeLimit: 30 seconds.
	gate := Semaphore new.
	named := [ :aString | Process allSubInstances detect: [ :each | each name = aString and: [ each isTerminated not ] ] ].
	outer := [
		         MCPCommand new
			         runForCaller: [ MCPCommand new runForCaller: [ gate wait ] named: 'mcp-command-probe inner' ]
			         named: 'mcp-command-probe outer' ] forkAt: Processor userSchedulingPriority named: 'mcp-command-probe caller'.
	[
		deadline := Time millisecondClockValue + 5000.
		[ gate isEmpty and: [ Time millisecondClockValue < deadline ] ] whileTrue: [ (Delay forMilliseconds: 10) wait ].
		self deny: gate isEmpty.
		self
			assert: (MCPCommand stoppingPriorityFor: outer) equals: Processor userSchedulingPriority + 1;
			assert: (MCPCommand stoppingPriorityFor: (named value: 'mcp-command-probe outer'))
			equals: Processor userSchedulingPriority + 1;
			assert: (MCPCommand stoppingPriorityFor: (named value: 'mcp-command-probe inner')) equals: Processor userSchedulingPriority ]
		ensure: [
				gate signal.
				deadline := Time millisecondClockValue + 5000.
				[ outer isTerminated or: [ Time millisecondClockValue > deadline ] ] whileFalse: [ (Delay forMilliseconds: 10) wait ].
				outer isTerminated ifFalse: [ outer terminate ] ]
]

{ #category : 'tests' }
MCPCommandTest >> testAStopWaitsForALibraryCallOfTheCallersCode [
	"Terminated in a call to a library, the process of the code would take with it the stack the call returns to, and the VM would crash. The stop waits until the call has returned."

	| caller entered target unwoundInTheCall worker |
	self timeLimit: 30 seconds.
	target := self classNamed: 'MCPToolRunTestsHeldTarget'.
	entered := Semaphore new.
	target shutGateDuring: [
			caller := [
				          MCPCommand new
					          runForCaller: [
							          worker := Processor activeProcess.
							          [
								          target new sortCallingBack: [
										          entered signal.
										          target waitAtGate ].
								          60 seconds wait ] ensure: [ target noteEnd ] ]
					          named: 'mcp-command-probe' ] forkAt: Processor userSchedulingPriority named: 'mcp-command-probe caller'.
			entered wait.
			[ caller terminate ] forkAt: Processor userSchedulingPriority + 1 named: 'mcp-command-probe stop'.
			(Delay forMilliseconds: 100) wait.
			unwoundInTheCall := worker isTerminated or: [ worker isTerminating ].
			self assert: target openGate description: 'The code was not stopped once its call returned.' ].
	self deny: unwoundInTheCall
]

{ #category : 'tests' }
MCPCommandTest >> testAnErrorTheCallersCodeLeavesUnhandledReachesTheCallWithItsStack [
	"The call's boundary describes the error where it was raised, so the code's process waits, its stack intact, until the call has handled it."

	| answer frame |
	answer := [ MCPCommand new runForCaller: [ self divideByZero ] named: 'mcp-command-probe' ]
		          on: ZeroDivide
		          do: [ :error |
				          frame := error signalerContext findContextSuchThat: [ :each | each method == (self class >> #divideByZero) ].
				          error return: 7 ].
	self assert: answer equals: 7.
	self deny: frame isNil
]

{ #category : 'tests' }
MCPCommandTest >> testTheCallersCodeResumesItsOwnNotifications [
	"Its notifications are its own, resumed as the image would resume them, and never reach the call."

	self
		assert: ([
				 MCPCommand new
					 runForCaller: [
							 Notification signal.
							 7 ]
					 named: 'mcp-command-probe' ]
				 on: Notification
				 do: [ :notification | notification return: 0 ])
		equals: 7
]

{ #category : 'tests' }
MCPCommandTest >> testTheCallersCodeRunsAtTheUserCodePriority [
	"Where a Playground, a test runner and the command line run it, whatever the priority of the call, which only waits for it: also when the call itself runs no higher, as a call made by code does."

	self
		assert: (self valueAsACall: [ MCPCommand new runForCaller: [ Processor activePriority ] named: 'mcp-command-probe' ])
		equals: Processor userSchedulingPriority.
	self
		assert: (MCPCommand new runForCaller: [ Processor activePriority ] named: 'mcp-command-probe')
		equals: Processor userSchedulingPriority
]

{ #category : 'tests' }
MCPCommandTest >> testTheCallersCodeThatEndsItsProcessSaysSo [
	"It has no value to answer, and the call does not wait for one."

	| error |
	error := self capture: [ MCPCommand new runForCaller: [ Processor activeProcess terminate ] named: 'mcp-command-probe' ].
	self assert: error errorCode equals: #EndedItsProcess
]

{ #category : 'tests' }
MCPCommandTest >> testTheCallersCodeThatRaisesAgainWhileUnwindingStillEnds [
	"Pharo re-arms a handler before unwinding to it, so what an ensure block raises while the code unwinds reaches the code's handler a second time. The call has handled the first already: the code still unwinds to the end, and the call goes on with its answer."

	| answer unwound |
	self timeLimit: 10 seconds.
	unwound := false.
	answer := [
		          MCPCommand new
			          runForCaller: [ [ [ self divideByZero ] ensure: [ self divideByZero ] ] ensure: [ unwound := true ] ]
			          named: 'mcp-command-probe' ]
		          on: ZeroDivide
		          do: [ :error | error return: 7 ].
	self assert: answer equals: 7.
	self assert: unwound
]

{ #category : 'tests' }
MCPCommandTest >> testTheCallersCodeUnwindsBeforeTheCallGoesOn [
	"When the call handles what the code raised, the code's ensure blocks have run once the call goes on, as they would in one process."

	| unwound |
	unwound := false.
	[ MCPCommand new runForCaller: [ [ self divideByZero ] ensure: [ unwound := true ] ] named: 'mcp-command-probe' ]
		on: ZeroDivide
		do: [ :error | error return: nil ].
	self assert: unwound
]
