"
Implements debug_watch's work: it compiles an expression, installs non-halting probes on the given methods, runs the expression with them in place, and removes them again before it prints what the expression answered, so the probes record its run alone. Nothing survives the call: the probes are taken out in an ensure block, and with them the link installer Pharo made for them once no link is left.

Installing a probe recompiles its method and regenerates the AST, so every target is located as a source interval on the pristine AST first, and each node is found again in a freshly fetched AST immediately before its own probe goes in. A source interval alone is ambiguous, since a statement and the sequence containing it can share one, so a target is matched on its node kind as well.

It answers itself, holding what it probed, what the probes recorded and what the expression answered.
"
Class {
	#name : 'MCPDebugWatchCommand',
	#superclass : 'MCPCommand',
	#instVars : [
		'methodReferences',
		'variableNames',
		'expression',
		'targets',
		'recordedHits',
		'resultText',
		'timeLimit',
		'previewLimit',
		'evaluation'
	],
	#classVars : [
		'Recording'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPDebugWatchCommand class >> methods: methodReferences variables: variableNames run: aString [
	"Probe the methods methodReferences name, on every assignment to one of variableNames, or on entry when there are none, while aString runs."

	^ self new initializeMethods: methodReferences variables: variableNames run: aString
]

{ #category : 'accessing' }
MCPDebugWatchCommand class >> recording [
	"Held by the call recording what its probes see. The probes record into the recording in progress, whichever call installed them, so one call records at a time."

	^ Recording ifNil: [ Recording := Semaphore forMutualExclusion ]
]

{ #category : 'private - probes' }
MCPDebugWatchCommand >> assignmentsIn: anAst forVariableNamed: aName [

	^ anAst allChildren select: [ :each | each isAssignment and: [ each variable name = aName ] ]
]

{ #category : 'private - executing' }
MCPDebugWatchCommand >> callersCode: aBlock ifFailed: failBlock [
	"The watched code is the point of the call, so its own failure to compile is reported rather than raised: failBlock gets its description. It is the caller's code, so its notifications are its own."

	^ [ self resumingEveryNotificationDuring: aBlock ]
		  on: Error
		  do: [ :error | failBlock value: (self descriptionOf: error) ]
]

{ #category : 'private - executing' }
MCPDebugWatchCommand >> compiledExpression [
	"The expression compiled as evaluate: compiles it, to be run apart: compiling sends methods a probe may sit in, the compiler's own, and the probes record only the run."

	^ self doItCompiler
		  source: expression;
		  compile
]

{ #category : 'private - executing' }
MCPDebugWatchCommand >> descriptionOf: anError [
	"Its class, then its message, if it has one that can be read."

	^ String streamContents: [ :stream |
			  stream << anError class name.
			  ([ anError messageText ]
				   on: Error
				   do: [ :ignored | '' ]) asString ifNotEmpty: [ :text | stream << ': ' << text ] ]
]

{ #category : 'private - probes' }
MCPDebugWatchCommand >> entryExpressionsIn: anAst [
	"What a method was given is the question a probe on its entry answers; a method given nothing
	can still say who received the call."

	| names |
	names := anAst arguments collect: [ :each | each name ].
	^ names ifEmpty: [ #( 'self' ) ]
]

{ #category : 'private - probes' }
MCPDebugWatchCommand >> entryNodeIn: anAst ifPresent: aBlock [
	"A method node cannot carry a watch, so its first statement stands for entering it, or the value that statement returns: a probe runs after its node, and Pharo refuses one after a return, after which nothing runs."

	| first |
	first := anAst body statements ifEmpty: [ ^ nil ] ifNotEmpty: [ :statements | statements first ].
	^ aBlock value: (first isReturn
			   ifTrue: [ first value ]
			   ifFalse: [ first ])
]

{ #category : 'accessing' }
MCPDebugWatchCommand >> evaluation [
	"How the expression ran, as evaluate tells it: its value, its failure, or why it was stopped, with what it wrote to the Transcript. Nil when it did not compile."

	^ evaluation
]

{ #category : 'executing' }
MCPDebugWatchCommand >> execute [
	"Answer myself, holding what was probed, what the probes recorded and what became of the expression. It is compiled before the probes go in and runs as evaluate runs code: at the priority the caller's code runs at, stopped at its time limit, or sooner when it runs away, its value previewed. The probes record its run alone, and are removed however it ends. One call records at a time: another, made meanwhile by another client or by the expression itself, fails rather than mix what the two record."

	| doIt installed recorder |
	self class recording
		critical: [
				targets := self locatedTargets.
				targets ifEmpty: [ ^ self signalNoTargets ].
				recordedHits := OrderedCollection new.
				doIt := self callersCode: [ self compiledExpression ] ifFailed: [ :failure |
						        resultText := failure.
						        ^ self ].
				installed := OrderedCollection new.
				recorder := MCPDebugWatchRecorder new limit: self hitLimit.
				[
					targets doWithIndex: [ :target :index |
						(self probeForTarget: target index: index) ifNotNil: [ :probe | installed add: probe ] ].
					evaluation := (MCPDebugWatchEvaluation code: expression timeLimit: timeLimit previewLimit: previewLimit)
						              doIt: doIt recorder: recorder;
						              execute ] ensure: [
						installed do: [ :each |
								[ each remove ]
									on: Error
									do: [ :ignored | nil ] ].
						self releaseLinkInstaller ].
				recordedHits := recorder hits.
				resultText := self resultTextFor: evaluation ]
		ifLocked: [
				MCPCommandError
					signalErrorCode: #DebugWatchInProgress
					message: 'Another debug_watch call is recording; call again once it has answered.'
					details: Dictionary new ]
]

{ #category : 'defaults' }
MCPDebugWatchCommand >> hitLimit [

	^ 200
]

{ #category : 'initialization' }
MCPDebugWatchCommand >> initializeMethods: methodReferenceCollection variables: variableNameCollection run: aString [

	methodReferences := methodReferenceCollection.
	variableNames := variableNameCollection.
	expression := aString
]

{ #category : 'private - probes' }
MCPDebugWatchCommand >> locatedTargets [
	"Every target is located before anything is installed, because the first installation rewrites
	the AST the later ones would have been read from."

	| located |
	located := OrderedCollection new.
	methodReferences do: [ :reference |
			| method label |
			method := reference compiledMethod.
			label := reference printString.
			self watchesVariables
				ifTrue: [
						variableNames do: [ :variableName |
								(self assignmentsIn: method ast forVariableNamed: variableName) do: [ :assignment |
										located add: {
												(#method -> label).
												(#compiledMethod -> method).
												(#watching -> variableName).
												(#label -> (String streamContents: [ :stream | stream << label << ' ' << variableName ])).
												(#expression -> variableName).
												(#interval -> assignment sourceInterval).
												(#nodeClass -> assignment class) } asDictionary ] ] ]
				ifFalse: [
						self entryNodeIn: method ast ifPresent: [ :entryNode |
								(self entryExpressionsIn: method ast) do: [ :name |
										located add: {
												(#method -> label).
												(#compiledMethod -> method).
												(#watching -> name).
												(#label -> (String streamContents: [ :stream | stream << label << ' ' << name ])).
												(#expression -> name).
												(#interval -> entryNode sourceInterval).
												(#nodeClass -> entryNode class) } asDictionary ] ] ] ].
	^ located
]

{ #category : 'private - probes' }
MCPDebugWatchCommand >> nodeMatching: aTarget ifFound: aBlock [
	"Answer what aBlock makes of the node, or nil when the method no longer has it. Installing an earlier probe regenerated this method's AST, so the node is found again now. A sequence of one statement has that statement's interval, so the node's class tells them apart."

	^ (aTarget at: #compiledMethod) ast allChildren
		  detect: [ :each | each sourceInterval = (aTarget at: #interval) and: [ each class == (aTarget at: #nodeClass) ] ]
		  ifFound: aBlock
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
MCPDebugWatchCommand >> recordedHits [
	"What the probes recorded, as the index of the target that recorded it and the value it saw, in order."

	^ recordedHits
]

{ #category : 'private - probes' }
MCPDebugWatchCommand >> releaseLinkInstaller [
	"Pharo's link installer, made by the first metalink, outlives the probes and reads again every method the image replaces. Before Pharo 12 that reading signals each global a replaced method names that the image no longer has, such as the old name of a class just renamed, and declares it in Undeclared. It goes once no link is installed, nor waits on a variable for the methods still to come, and the next link makes another."

	| registry |
	registry := MetaLink linkInstaller linksRegistry.
	(MetaLink allInstances anySatisfy: [ :each | each hasNodes or: [ registry hasPermaLinks: each ] ]) ifFalse: [
		MetaLink uninstallAll ]
]

{ #category : 'accessing' }
MCPDebugWatchCommand >> resultText [
	"What the expression answered, printed, or what it failed with."

	^ resultText
]

{ #category : 'private - executing' }
MCPDebugWatchCommand >> resultTextFor: anEvaluation [
	"What the expression answered, previewed, or what it failed with, running or printing; nil when it did not end, which the evaluation says."

	| ending |
	ending := anEvaluation ending.
	ending = #value ifTrue: [
			^ anEvaluation answeredTheTranscript
				  ifTrue: [ 'Transcript' ]
				  ifFalse: [ anEvaluation preview ] ].
	(#( #runtimeFailure #printFailure ) includes: ending) ifTrue: [ ^ self descriptionOf: anEvaluation failure ].
	^ nil
]

{ #category : 'private - probes' }
MCPDebugWatchCommand >> scriptForTarget: aTarget index: anIndex [
	"The script is compiled against the frame it fires in, so it can name the variable directly and
	let the compiler resolve it as a temporary, an argument or an instance variable."

	^ String streamContents: [ :stream |
		  stream << 'MCPDebugWatchRecorder record: ' << anIndex printString << ' value: ' << (aTarget at: #expression) ]
]

{ #category : 'private - errors' }
MCPDebugWatchCommand >> signalNoTargets [

	| message |
	message := self watchesVariables
		           ifTrue: [ 'None of the named variables are assigned in the named methods.' ]
		           ifFalse: [ 'None of the named methods has a statement to probe.' ].
	^ MCPCommandError signalErrorCode: #DebugWatchNothingToProbe message: message details: {
			  (#method -> (methodReferences collect: [ :each | each printString ] as: Array)).
			  (#variable -> variableNames asArray) } asDictionary
]

{ #category : 'accessing' }
MCPDebugWatchCommand >> targets [
	"What was probed, one per variable assignment or method entry, each with the method it is in and what it watches."

	^ targets
]

{ #category : 'initialization' }
MCPDebugWatchCommand >> timeLimit: seconds previewLimit: anInteger [
	"Run the expression as evaluate runs code: stopped after seconds, its value previewed in at most anInteger characters."

	timeLimit := seconds.
	previewLimit := anInteger
]

{ #category : 'testing' }
MCPDebugWatchCommand >> watchesVariables [

	^ variableNames isNotEmpty
]
