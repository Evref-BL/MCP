"
Tests debug_watch: what it records, what it answers when the watched code fails, and that it leaves no probe behind and the links it did not set in place.
"
Class {
	#name : 'MCPToolDebugWatchTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'private - classes' }
MCPToolDebugWatchTest >> fixtureClassNames [

	^ #( #MCPDebugWatchTestLinkTarget )
]

{ #category : 'private' }
MCPToolDebugWatchTest >> seriesFor: aMethodName watching: aVariableName in: data [

	^ (data at: #watched)
		  detect: [ :each | (each at: #method) = aMethodName and: [ (each at: #watching) = aVariableName ] ]
		  ifNone: [ nil ]
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testAProcessLeftInAWatchedMethodFinishesItAfterTheWatch [
	"A probe sits in a method any process may run. One still in the method when the watch ends runs into the probe after its removal, where Pharo's hit announcement asks the frame's source node, which the method no longer gives: the failure, in a process with no handler, quit a headless image. This process waits in an assignment the watch probes, entered once the probes are in."

	| gate done probed answer data |
	gate := Semaphore new.
	done := Semaphore new.
	probed := false.
	[
		[ (MCPDebugWatchTestTarget >> #sumOf:) hasMetaLinks or: [ gate isSignaled ] ] whileFalse: [ (Delay forMilliseconds: 1) wait ].
		answer := [
			          MCPDebugWatchTestTarget new sumOf: {
					          1.
					          [
						          probed := thisContext sender compiledCode method hasMetaLinks.
						          gate wait.
						          2 ] } ]
			          on: Error
			          do: [ :error | error ].
		done signal ] fork.
	data := [
		        self dataFrom: (self watchWith: {
					         (#method -> 'MCPDebugWatchTestTarget>>sumOf:').
					         (#variable -> 'total').
					         (#run -> '(Delay forMilliseconds: 50) wait. MCPDebugWatchTestTarget new sumOf: #( 1 2 )') } asDictionary) ] ensure: [
		        gate signal ].
	self deny: (done waitTimeoutSeconds: 5).
	self assert: probed.
	self assert: answer equals: 3.
	self assert: (data at: #result) equals: '3'.
	self deny: (MCPDebugWatchTestTarget >> #sumOf:) hasMetaLinks
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testAWatchedValueIsPrintedWithinItsLimit [
	"A probe prints the value it sees where it fires, and stops at the limit, so a value whose printing never ends cannot hold back the process that runs into it, nor fill the answer."

	| recorder text |
	recorder := MCPDebugWatchRecorder new.
	recorder record: 1 value: MCPToolEndlessPrintTarget new.
	text := recorder hits first value.
	self assert: text size equals: recorder valueCharacterLimit + 3.
	self assert: (text endsWith: '...')
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testAnExpressionThatNeverEndsIsStoppedAtItsTimeLimit [
	"It is stopped as evaluate stops code, and the call answers that, with the values the probes recorded until then, and without evaluate's advice to fork longer work, which would run once the probes are out. The text a client reads says it too: where the code was, then the values. The command is given 0.3 s, finer than timeoutSeconds can say."

	| error result series text tool |
	self timeLimit: 30 seconds.
	tool := MCPToolDebugWatch new.
	result := (tool resultForWatch: ((MCPDebugWatchCommand
			             methods: { (MCPMethodReference fromString: 'MCPDebugWatchTestTarget>>sumTo:') }
			             variables: #(  )
			             run: 'MCPDebugWatchTestTarget new sumTo: 2. [ true ] whileTrue')
			            timeLimit: 0.3 previewLimit: tool evaluateTool resultPreviewCharacterLimit;
			            execute)) asJRPCJSON.
	self assert: (self resultIndicatesError: result).
	self assert: (self summaryFrom: result) equals: 'Evaluation stopped after 0.3 s, its time limit.'.
	error := self errorFrom: result.
	self assert: (error at: #errorCode) equals: 'EvaluationTimedOut'.
	self deny: (error includesKey: #hint).
	series := self seriesFor: 'MCPDebugWatchTestTarget>>sumTo:' watching: 'n' in: error.
	self assert: (series at: #values) equals: #( '2' ).
	text := self textFrom: result.
	self assert: text lines first equals: 'Evaluation stopped after 0.3 s, its time limit.'.
	self assert: (text lines includes: 'Stopped in:').
	self assert: (text lines includes: '  method=MCPDebugWatchTestTarget>>sumTo: watching=n').
	self assert: (text lines includes: '    values: [2]').
	self deny: (MCPDebugWatchTestTarget >> #sumTo:) hasMetaLinks
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testEntryWatchRecordsTheArgumentsOfEveryCall [

	| data series |
	data := self dataFrom: (self watchWith: {
				         (#method -> 'MCPDebugWatchTestTarget>>sumTo:').
				         (#run -> 'MCPDebugWatchTestTarget new sumTo: 2. MCPDebugWatchTestTarget new sumTo: 5') } asDictionary).
	series := self seriesFor: 'MCPDebugWatchTestTarget>>sumTo:' watching: 'n' in: data.
	self deny: series isNil.
	self assert: (series at: #values) equals: #( '2' '5' )
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testKeepsALinkSetElsewhereThatWaitsOnAVariable [
	"A link on a variable no method uses yet holds no node, and waits in Pharo's link installer for the methods still to come."

	| target link |
	target := self
		          createClassNamed: self fixtureClassNames first
		          superclassName: 'Object'
		          slots: #( unused )
		          classSlots: #(  ).
	link := MetaLink new.
	target link: link toVariableNamed: #unused option: #write.
	[
		self watchWith: {
				(#method -> 'MCPDebugWatchTestTarget>>sumTo:').
				(#run -> 'MCPDebugWatchTestTarget new sumTo: 1') } asDictionary.
		self ensureMethodSource: 'writeUnused unused := 1' protocol: 'fixtures' on: target.
		self assert: (target >> #writeUnused) hasMetaLinks ] ensure: [ link uninstall ]
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testLeavesNoProbeBehindWhenTheWatchedCodeFails [

	| registry linkedElsewhere |
	registry := MetaLink linkInstaller linksRegistry.
	linkedElsewhere := MetaLink allInstances anySatisfy: [ :each | each hasNodes or: [ registry hasPermaLinks: each ] ].
	self watchWith: {
			(#method -> 'MCPDebugWatchTestTarget>>failingSumTo:').
			(#variable -> 'total').
			(#run -> 'MCPDebugWatchTestTarget new failingSumTo: 3') } asDictionary.
	self deny: (MCPDebugWatchTestTarget >> #failingSumTo:) hasMetaLinks.
	"Nor the link installer the probes made, which would go on reading every method the image changes, unless a link set elsewhere keeps it."
	linkedElsewhere ifFalse: [ self assert: (MetaLink instVarNamed: #linkInstaller) isNil ]
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testNamesSeveralMethodsAndVariablesInOneCall [

	| data |
	data := self dataFrom: (self watchWith: {
				         (#method -> #( 'MCPDebugWatchTestTarget>>sumTo:' 'MCPDebugWatchTestTarget class>>doubleOf:' )).
				         (#variable -> #( 'total' 'doubled' )).
				         (#run -> 'MCPDebugWatchTestTarget new sumTo: 2. MCPDebugWatchTestTarget doubleOf: 5') } asDictionary).
	self assert: (self seriesFor: 'MCPDebugWatchTestTarget>>sumTo:' watching: 'total' in: data) isNotNil.
	self
		assert: ((self seriesFor: 'MCPDebugWatchTestTarget class>>doubleOf:' watching: 'doubled' in: data) at: #values)
		equals: #( '5' '10' ).
	"A variable that no assignment in a method mentions simply has no series there."
	self assert: (self seriesFor: 'MCPDebugWatchTestTarget>>sumTo:' watching: 'doubled' in: data) isNil
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testOneCallRecordsAtATime [
	"Probes record into the recording in progress, whichever call installed them, so a call made while another records, here by the watched expression itself, fails rather than mix what the two record."

	| data |
	data := self dataFrom: (self watchWith: {
				         (#method -> 'MCPDebugWatchTestTarget>>sumTo:').
				         (#run
				          ->
				          'MCPDebugWatchTestTarget new sumTo: 2. ((MCP callTool: ''debug_watch'' with: { #method -> ''MCPDebugWatchTestTarget>>sumTo:''. #run -> ''MCPDebugWatchTestTarget new sumTo: 3'' }) structuredContent at: #error) at: #errorCode') }
				         asDictionary).
	self assert: (data at: #result) equals: '''DebugWatchInProgress'''
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testRecordsEveryAssignmentToAWatchedVariable [

	| data series |
	data := self dataFrom: (self watchWith: {
				         (#method -> 'MCPDebugWatchTestTarget>>sumTo:').
				         (#variable -> 'total').
				         (#run -> 'MCPDebugWatchTestTarget new sumTo: 3') } asDictionary).
	series := self seriesFor: 'MCPDebugWatchTestTarget>>sumTo:' watching: 'total' in: data.
	self deny: series isNil.
	self assert: (series at: #values) equals: #( '0' '1' '3' '6' ).
	self assert: (data at: #result) equals: '6'
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testRecordsTheRunOfTheExpressionAlone [
	"Compiling the expression and printing its value send methods a probe may sit in, the compiler's own, and what they sent took the place of the expression's values, up to the limit on what is recorded."

	| data |
	data := self dataFrom: (self watchWith: {
				         (#method -> 'Object>>yourself').
				         (#run -> '1 to: 200 do: [ :each | each yourself ]') } asDictionary).
	self
		assert: ((self seriesFor: 'Object>>yourself' watching: 'self' in: data) at: #values)
		equals: ((1 to: 200) collect: [ :each | each printString ])
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testReportsAnExpressionThatDoesNotCompileAndRunsNothing [
	"The expression is compiled before any probe goes in, so one that does not compile is reported with nothing recorded."

	| data |
	data := self dataFrom: (self watchWith: {
				         (#method -> 'Object>>yourself').
				         (#run -> '1 +') } asDictionary).
	self assert: ((data at: #result) includesSubstring: 'Variable or expression expected').
	self assertEmpty: ((self seriesFor: 'Object>>yourself' watching: 'self' in: data) at: #values).
	self deny: (Object >> #yourself) hasMetaLinks
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testReportsTheFailureOfTheWatchedCodeAsItsResult [

	| data series |
	data := self dataFrom: (self watchWith: {
				         (#method -> 'MCPDebugWatchTestTarget>>failingSumTo:').
				         (#variable -> 'total').
				         (#run -> 'MCPDebugWatchTestTarget new failingSumTo: 3') } asDictionary).
	self assert: ((data at: #result) includesSubstring: 'ZeroDivide').
	series := self seriesFor: 'MCPDebugWatchTestTarget>>failingSumTo:' watching: 'total' in: data.
	self assert: (series at: #values) equals: #( '0' '1' '3' '6' )
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testTheExpressionRunsAtTheUserCodePriority [
	"A call is served above the caller's code, and the watched expression runs where a Playground runs it, at the priority Pharo gives user code."

	| data |
	data := self valueAsACall: [
			        self dataFrom: (self watchWith: {
						         (#method -> 'MCPDebugWatchTestTarget>>sumTo:').
						         (#run -> 'MCPDebugWatchTestTarget new sumTo: 2. Processor activePriority') } asDictionary) ].
	self assert: (data at: #result) equals: Processor userSchedulingPriority printString
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testTheValueIsPreviewedAsEvaluatePreviewsIt [
	"Within evaluate's limit of characters, saying so when it was cut."

	| data |
	data := self dataFrom: (self watchWith: {
				         (#method -> 'MCPDebugWatchTestTarget>>sumTo:').
				         (#run -> 'MCPDebugWatchTestTarget new sumTo: 2. String new: 20000 withAll: $a') } asDictionary).
	self assert: (data at: #result) size < 20000.
	self assert: (data at: #truncated)
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testTimeoutSecondsIsEvaluates [
	"The expression runs as evaluate runs code, within the same limits."

	| evaluateProperty property |
	property := self inputPropertyNamed: 'timeoutSeconds' inTool: MCPToolDebugWatch new.
	evaluateProperty := self inputPropertyNamed: 'timeoutSeconds' inTool: MCPToolEvaluate new.
	self assert: property type equals: 'integer'.
	#( #default #minimum #maximum ) do: [ :key |
		self assert: (property extraProperties at: key) equals: (evaluateProperty extraProperties at: key) ].
	self deny: (MCPToolDebugWatch new inputSchema required includes: 'timeoutSeconds')
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testUnreadableMethodReferenceTeachesTheSyntax [
	"debug_watch has no class argument, so the help mentions none."

	| result |
	result := self watchWith: {
			          (#method -> 'not a method').
			          (#run -> '1') } asDictionary.
	self assert: (self resultIndicatesError: result).
	self assert:
		((self summaryFrom: result) endsWith: 'Write a method as Class>>selector, or Class class>>selector for the class side.')
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testVariableNoMethodAssignsIsAnError [

	| result |
	result := self watchWith: {
			          (#method -> 'MCPDebugWatchTestTarget>>sumTo:').
			          (#variable -> 'noSuchVariable').
			          (#run -> '1') } asDictionary.
	self assert: (self resultIndicatesError: result).
	self assert: ((self summaryFrom: result) includesSubstring: 'None of the named variables')
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testWatchedCodeGetsTheDefaultActionOfANotificationTheBoundaryRefuses [
	"The watched code is the caller's, not a change of the tool's, so a notification the boundary refuses to resume gets its default action there, as it would with no tool calling."

	| data result series |
	result := self watchWith: {
			          (#method -> 'MCPDebugWatchTestTarget>>sumTo:').
			          (#run -> 'MCPDebugWatchTestTarget new sumTo: 2. MCPToolRefusedNotification signal') } asDictionary.
	self deny: (self resultIndicatesError: result).
	data := self dataFrom: result.
	self assert: (data at: #result) equals: '#mcpDefaultAction'.
	series := self seriesFor: 'MCPDebugWatchTestTarget>>sumTo:' watching: 'n' in: data.
	self assert: (series at: #values) equals: #( '2' )
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testWatchesAMethodItsOwnProbeSends [
	"Compiling a probe's script sends yourself, compiling and printing the expression do too, and other processes send it as well: the probe fired again inside its own work without end, a process it fired in before its script was set failed, which quits a headless image, and the compiler's sends were recorded as the expression's."

	| data result |
	result := self watchWith: {
			          (#method -> 'Object>>yourself').
			          (#run -> '3 yourself') } asDictionary.
	self deny: (self resultIndicatesError: result).
	data := self dataFrom: result.
	self assert: (data at: #result) equals: '3'.
	self assert: ((self seriesFor: 'Object>>yourself' watching: 'self' in: data) at: #values) equals: #( '3' ).
	self deny: (Object >> #yourself) hasMetaLinks
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testWatchesMethodsOfOneStatement [
	"A method of one statement has the interval of its body, which cannot carry a probe, and Pharo refuses one after a return: a method answering an argument or self, or sending one message, failed with Pharo's own error."

	| data |
	data := self dataFrom: (self watchWith: {
				         (#method
				          -> #( 'MCPDebugWatchTestTarget class>>echo:' 'MCPDebugWatchTestTarget>>itself' 'MCPDebugWatchTestTarget>>print:' )).
				         (#run -> 'MCPDebugWatchTestTarget echo: 7. MCPDebugWatchTestTarget new itself; print: 5') } asDictionary).
	self assert: ((self seriesFor: 'MCPDebugWatchTestTarget class>>echo:' watching: 'n' in: data) at: #values) equals: #( '7' ).
	self
		assert: ((self seriesFor: 'MCPDebugWatchTestTarget>>itself' watching: 'self' in: data) at: #values)
		equals: #( 'a MCPDebugWatchTestTarget' ).
	self assert: ((self seriesFor: 'MCPDebugWatchTestTarget>>print:' watching: 'n' in: data) at: #values) equals: #( '5' )
]

{ #category : 'tests' }
MCPToolDebugWatchTest >> testWhatTheExpressionWritesToTheTranscriptIsAnswered [
	"As evaluate answers it, beside the value."

	| data |
	data := self dataFrom: (self watchWith: {
				         (#method -> 'MCPDebugWatchTestTarget>>sumTo:').
				         (#run -> 'Transcript show: ''summing''. MCPDebugWatchTestTarget new sumTo: 2') } asDictionary).
	self assert: (data at: #transcript) equals: 'summing'.
	self assert: (data at: #result) equals: (MCPDebugWatchTestTarget new sumTo: 2) printString
]

{ #category : 'private' }
MCPToolDebugWatchTest >> watchWith: someArguments [

	^ self callToolNamed: 'debug_watch' withArguments: someArguments
]
