"
Tests profile_run: that it answers where the code's time goes, and answers as evaluate does for code that does not compile, fails or is stopped.
"
Class {
	#name : 'MCPToolRunProfileTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'private' }
MCPToolRunProfileTest >> profileWith: someArguments [

	^ self callToolNamed: 'profile_run' withArguments: someArguments
]

{ #category : 'tests' }
MCPToolRunProfileTest >> testAnswersWhereTheTimeOfTheCodeGoes [
	"The summary, with the frame nearly every sample went through, then each method's share, what it calls included, and each method's own, named as Pharo names them."

	| data result text |
	result := self profileWith: {
			          (#code -> 'MCPProfileTestTarget new run').
			          (#runs -> 20) } asDictionary.
	data := self dataFrom: result.
	self assert: (data at: #runs) equals: 20.
	self assert: (data at: #through) equals: 'MCPProfileTestTarget>>run'.
	self assert:
		((data at: #methods) anySatisfy: [ :each | (each at: #class) = 'MCPProfileTestTarget' and: [ (each at: #selector) = 'slow' ] ]).
	self assert: ((data at: #ownShares) first at: #selector) equals: 'spin:'.
	text := self textFrom: result.
	self assert: (text lines first endsWith: ' went through MCPProfileTestTarget>>run.').
	self assert: (text lines anySatisfy: [ :each | each endsWith: '% MCPProfileTestTarget>>slow' ])
]

{ #category : 'tests' }
MCPToolRunProfileTest >> testAssignsAnUndeclaredNameAsAPlaygroundDoes [
	"The code is compiled as evaluate compiles it."

	| result |
	result := self profileWith: {
			          (#code -> 'total := 0. 1 to: 10 do: [ :each | total := total + each ]. total').
			          (#runs -> 2) } asDictionary.
	self assert: ((self dataFrom: result) at: #runs) equals: 2
]

{ #category : 'tests' }
MCPToolRunProfileTest >> testCodeStoppedAtItsLimitIsToldOfRuns [
	"Stopped as evaluate stops code, and answered so, with advice on profiling it in less time instead of evaluate's on running longer work: fewer runs when there were several, and a fork. Stopping the code stops its sampler: MessageTally runs one at a time, and refuses another while one runs. The command is given 0.3 s, finer than timeoutSeconds can say."

	| error result |
	self timeLimit: 30 seconds.
	result := (MCPToolRunProfile new resultForEvaluation:
		           ((MCPProfileEvaluation code: '[ true ] whileTrue' timeLimit: 0.3 previewLimit: 100)
			            runs: 1;
			            execute)) asJRPCJSON.
	self assert: (self resultIndicatesError: result).
	self assert: (self summaryFrom: result) equals: 'Evaluation stopped after 0.3 s, its time limit.'.
	error := self errorFrom: result.
	self assert: (error at: #errorCode) equals: 'EvaluationTimedOut'.
	self assert: (error at: #hint) first equals: 'Profile longer work in a forked process that writes the profile to a file:'.
	self
		assert: (MCPToolRunProfile new stoppedHintLinesFor: (MCPProfileEvaluation new runs: 3)) first
		equals: 'Fewer runs take less time.'.
	self
		assert: (MCPToolRunProfile new stoppedHintLinesFor: MCPProfileEvaluation new) first
		equals: 'Left out, runs ran the code twice to warm up, then again and again: runs: 1 runs it once.'.
	self assert: ((self textFrom: result) lines includes: 'Stopped in:').
	self assert: (MCPProfile of: [ MCPProfileTestTarget new fast ] runs: 1) runs equals: 1
]

{ #category : 'tests' }
MCPToolRunProfileTest >> testCodeThatDoesNotCompileIsAnsweredAsEvaluateAnswersIt [
	"Up to the compiler's own frames, which some Pharo versions show and which differ: the code is compiled, not evaluated, before it runs."

	| evaluated profiled |
	profiled := self profileWith: { (#code -> '1 +') } asDictionary.
	evaluated := self callToolNamed: 'evaluate' withArguments: { (#code -> '1 +') } asDictionary.
	self assert: (self resultIndicatesError: profiled).
	self assert: ((self errorFrom: profiled) at: #errorCode) equals: ((self errorFrom: evaluated) at: #errorCode).
	self assert: (self summaryFrom: profiled) equals: (self summaryFrom: evaluated)
]

{ #category : 'tests' }
MCPToolRunProfileTest >> testCodeThatFailsIsAnsweredAsEvaluateAnswersIt [

	| result |
	result := self profileWith: { (#code -> '1 / 0') } asDictionary.
	self assert: (self resultIndicatesError: result).
	self assert: ((self errorFrom: result) at: #errorCode) equals: 'EvaluationRuntimeError'.
	self
		assert: (self summaryFrom: result)
		equals: (self summaryFrom: (self callToolNamed: 'evaluate' withArguments: { (#code -> '1 / 0') } asDictionary))
]

{ #category : 'tests' }
MCPToolRunProfileTest >> testPrintsBytesInThreeDigits [
	"In the unit that keeps three digits under 1024 once rounded, with the places the rounded value takes."

	| tool |
	tool := MCPToolRunProfile new.
	self
		assert: (#( 512 10238 20480 102350 1048575 1258291 5368709120 ) collect: [ :each |
				 String streamContents: [ :stream | tool printBytes: each on: stream ] ])
		equals: #( '512 bytes' '10.0 KB' '20.0 KB' '100 KB' '1.00 MB' '1.20 MB' '5.00 GB' )
]

{ #category : 'tests' }
MCPToolRunProfileTest >> testRunsLeftOutWarmUpThenSampleForAWhile [
	"The second run, unsampled, counts the bytes a run allocates, and the summary says them."

	| evaluation |
	evaluation := (MCPProfileEvaluation code: 'MCPProfileTestTarget new fast' timeLimit: 10 previewLimit: 100)
		              samplingMilliseconds: 50;
		              execute.
	self assert: evaluation ending equals: #value.
	self assert: evaluation answer runs > 1.
	self assert: evaluation answer allocatedBytes isInteger.
	self assert:
		((MCPToolRunProfile new textFor: evaluation answer) lines first includesSubstring: ' The second run, unsampled, allocated ')
]

{ #category : 'tests' }
MCPToolRunProfileTest >> testTimeoutSecondsIsEvaluates [
	"The code runs as evaluate runs code, within the same limits."

	| evaluateProperty property |
	property := self inputPropertyNamed: 'timeoutSeconds' inTool: MCPToolRunProfile new.
	evaluateProperty := self inputPropertyNamed: 'timeoutSeconds' inTool: MCPToolEvaluate new.
	self assert: property type equals: 'integer'.
	#( #default #minimum #maximum ) do: [ :key |
		self assert: (property extraProperties at: key) equals: (evaluateProperty extraProperties at: key) ].
	self deny: (MCPToolRunProfile new inputSchema required includes: 'timeoutSeconds')
]
