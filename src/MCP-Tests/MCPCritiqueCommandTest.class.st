"
Tests how the calls of critique_run share the image: one runs its rules at a time, below the priority calls are served at, and stops at its time limit or once nobody waits for it.
"
Class {
	#name : 'MCPCritiqueCommandTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Commands',
	#package : 'MCP-Tests',
	#tag : 'Commands'
}

{ #category : 'private' }
MCPCritiqueCommandTest >> commandFor: aRun milliseconds: anInteger [

	^ (MCPCritiqueCommand milliseconds: anInteger)
		  runFrom: [ aRun ] until: [ :run | false ];
		  yourself
]

{ #category : 'private' }
MCPCritiqueCommandTest >> runThat: aBlock [
	"A run of one rule on the methods of a class, which evaluates aBlock before the rule runs on each."

	^ MCPCritiqueRun
		  ruleClasses: { ReLongMethodsRule }
		  scope: (MCPCritiqueScope on: (MCPCompiledMethodScopeQuery new
					    classNames: { MCPCritiqueRun name };
					    yourself))
		  runsOn: [ :rule :entity |
				  aBlock value.
				  true ]
		  entry: [ :critique :rule :entity | critique ]
]

{ #category : 'tests' }
MCPCritiqueCommandTest >> testACallWhoseTurnDoesNotComeIsRefused [

	| done gate run started |
	done := Semaphore new.
	gate := Semaphore new.
	started := Semaphore new.
	run := self runThat: [
			       started signal.
			       gate wait.
			       gate signal ].
	[ [ (self commandFor: run milliseconds: 60000) execute ] ensure: [ done signal ] ] fork.
	[
		self deny: (started waitTimeoutSeconds: 10).
		self
			should: [ (self commandFor: (self runThat: [ self fail ]) milliseconds: 100) execute ]
			raise: MCPCommandError
			whoseDescriptionIncludes: 'Other critique_run calls came first'
			description: 'A call waits no longer than its time limit' ] ensure: [
			gate signal.
			done waitTimeoutSeconds: 10 ].
	self assert: run isComplete
]

{ #category : 'tests' }
MCPCritiqueCommandTest >> testARunThatFailsIsNotGoneOnWith [

	| run |
	run := self runThat: [ KeyNotFound signal ].
	run hits keepFor: #zoo.
	self assert: (run hits answers: #zoo).
	self should: [ (self commandFor: run milliseconds: 60000) execute ] raise: KeyNotFound.
	self deny: (run hits answers: #zoo)
]

{ #category : 'tests' }
MCPCritiqueCommandTest >> testAStepThatDoesNotEndIsStopped [
	"The caller is told which rule it was, and on what."

	| run |
	run := self runThat: [ [ true ] whileTrue: [ 10 milliSeconds wait ] ].
	(self commandFor: run milliseconds: 10) execute.
	self assert: run wasStopped.
	self assert: (run stuckText beginsWith: 'ReLongMethodsRule had not ended on MCPCritiqueRun')
]

{ #category : 'tests' }
MCPCritiqueCommandTest >> testCallsRunTheirRulesInTheOrderTheyCame [

	| done events gate started |
	events := OrderedCollection new.
	done := Semaphore new.
	gate := Semaphore new.
	started := Semaphore new.
	#( first second third ) do: [ :each |
			| command run |
			run := self runThat: [
					       started signal.
					       gate wait.
					       gate signal.
					       (events includes: each) ifFalse: [ events add: each ] ].
			command := self commandFor: run milliseconds: 60000.
			[ [ command execute ] ensure: [ done signal ] ] forkAt: Processor activePriority + 1.
			each = #first ifTrue: [ self deny: (started waitTimeoutSeconds: 10) ] ].
	gate signal.
	3 timesRepeat: [ self deny: (done waitTimeoutSeconds: 10) ].
	self assert: events asArray equals: #( first second third )
]

{ #category : 'tests' }
MCPCritiqueCommandTest >> testRulesRunAtThePriorityOfACallersCode [
	"The image takes and answers other calls above it."

	| priorities |
	priorities := Set new.
	(self commandFor: (self runThat: [ priorities add: Processor activePriority ]) milliseconds: 60000) execute.
	self assert: priorities asArray equals: { MCPCommand userCodePriority }
]

{ #category : 'tests' }
MCPCritiqueCommandTest >> testStopsAtItsTimeLimitAndGoesOnLater [

	| run steps |
	steps := 0.
	run := self runThat: [
			       steps := steps + 1.
			       steps < 5 ifTrue: [ 100 milliSeconds wait ] ].
	(self commandFor: run milliseconds: 250) execute.
	self assert: run wasStopped.
	self deny: run isComplete.
	self assert: (steps between: 1 and: 4).
	(self commandFor: run milliseconds: 60000) execute.
	self assert: run isComplete.
	self assert: steps equals: MCPCritiqueRun methods size + MCPCritiqueRun class methods size
]

{ #category : 'tests' }
MCPCritiqueCommandTest >> testStopsOnceItsClientHasLeft [
	"A client that gave up closes its connection."

	| client command done listener run server |
	done := Semaphore new.
	listener := Socket newTCP.
	client := Socket newTCP.
	[
		listener listenOn: 0 backlogSize: 5 interface: #[ 127 0 0 1 ].
		client connectTo: #[ 127 0 0 1 ] port: listener localPort.
		server := listener waitForAcceptFor: 10.
		MCPCurrentConnection value: (SocketStream on: server) during: [
				run := self runThat: [ 20 milliSeconds wait ].
				command := self commandFor: run milliseconds: 60000 ].
		self deny: command hasToStop.
		[ [ command execute ] ensure: [ done signal ] ] fork.
		100 milliSeconds wait.
		client closeAndDestroy.
		self deny: (done waitTimeoutSeconds: 10).
		self assert: run wasStopped.
		self deny: run isComplete ] ensure: [
			listener destroy.
			client destroy.
			server ifNotNil: [ server destroy ] ]
]
