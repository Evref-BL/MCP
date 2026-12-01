"
Print debugging without editing the method: Pharo WatchDebugPoints go in, the expression runs, the probes come out, and the values they saw are answered.
"
Class {
	#name : 'MCPToolDebugWatch',
	#superclass : 'MCPToolDebug',
	#category : 'MCP-IDE-Tools',
	#package : 'MCP-IDE',
	#tag : 'Tools'
}

{ #category : 'metadata' }
MCPToolDebugWatch class >> toolName [

	^ 'debug_watch'
]

{ #category : 'metadata' }
MCPToolDebugWatch >> additionalKeywords [

	^ #( 'watch' 'trace' 'log' 'print' 'value' 'variable' 'probe' 'observe' 'instrument' )
]

{ #category : 'private - results' }
MCPToolDebugWatch >> contentTextForStructuredContent: structuredContent [
	"An expression that did not end reads as evaluate's answer for such code, then the values the probes recorded until then, which are what the call is for. They come in the error's details, which only this rendering reads."

	| error watched |
	error := structuredContent at: #error ifAbsent: [ ^ super contentTextForStructuredContent: structuredContent ].
	watched := error at: #watched ifAbsent: [ ^ super contentTextForStructuredContent: structuredContent ].
	^ String streamContents: [ :stream |
			  stream nextPutAll: (self evaluateTool contentTextForStructuredContent: (structuredContent copy
						    at: #error put: (error copy
								     removeKey: #watched;
								     yourself);
						    yourself)).
			  self
				  valueTextOn: stream
				  for: watched
				  labelled: 'watched'
				  indent: '' ]
]

{ #category : 'private - results' }
MCPToolDebugWatch >> dataFor: aWatch [
	"What the expression answered, previewed within evaluate's limit, or what it failed with; each watched variable's values; and what it wrote to the Transcript."

	| data |
	data := Dictionary new.
	data at: #result put: aWatch resultText.
	data at: #watched put: (self watchedFor: aWatch).
	aWatch evaluation ifNotNil: [ :evaluation |
			self evaluateTool addTranscriptOf: evaluation to: data.
			(evaluation ending = #value and: [ evaluation answeredTheTranscript not and: [ evaluation hasTruncatedPreview ] ]) ifTrue: [
				data at: #truncated put: true ] ].
	^ data
]

{ #category : 'metadata' }
MCPToolDebugWatch >> description [

	^ 'Record what variables hold while an expression runs, without stopping it. Probes are removed before the call answers, so nothing is left installed and no debug session is created.'
]

{ #category : 'private' }
MCPToolDebugWatch >> evaluateTool [
	"The expression runs as evaluate runs code, so its limits, and what a call answers for code that did not end, are evaluate's."

	^ MCPToolEvaluate new
]

{ #category : 'private - schema' }
MCPToolDebugWatch >> inputProperties [

	^ {
		  (self
			   stringOrArraySchemaNamed: 'method'
			   description: 'A method to probe, as Class>>selector or Class class>>selector. One of them, or several.'
			   itemDescription: 'One method.').
		  (self
			   stringOrArraySchemaNamed: 'variable'
			   description:
			   'A variable to record on every assignment to it. One of them, or several. Left out, the receiver is recorded when each method is entered.'
			   itemDescription: 'One variable.').
		  (self schemaPropertyNamed: 'run' type: 'string' description: 'Smalltalk to evaluate while the probes are installed.').
		  ((self
			    integerSchemaPropertyNamed: 'timeoutSeconds'
			    description: 'Stop the expression after this many seconds; a limit longer than the client waits loses the answer.'
			    default: self evaluateTool defaultTimeoutSeconds)
			   minimum: 1;
			   maximum: self evaluateTool maximumTimeoutSeconds;
			   yourself) }
]

{ #category : 'private - request' }
MCPToolDebugWatch >> methodReferencesIn: request [
	"The methods to probe, each read as Class>>selector or Class class>>selector. One that does not read so, or none at all, is the caller's mistake, said before any method is looked up."

	| references |
	references := (request stringCollectionArgumentNamed: 'method') collect: [ :each |
			              (MCPMethodReference fromString: each) ifNil: [
					              MCPCommandError
						              signalErrorCode: #MethodReferenceUnreadable
						              message: (String streamContents: [ :stream |
								               stream << 'Could not read ' << each printString << ' as a method. ' << MCPMethodReference helpText ])
						              details: { (#method -> each) } asDictionary ] ].
	references ifEmpty: [
			MCPCommandError
				signalErrorCode: #DebugWatchTargetMissing
				message: 'debug_watch needs at least one method to probe.'
				details: Dictionary new ].
	^ references
]

{ #category : 'private - schema' }
MCPToolDebugWatch >> requiredInputProperties [

	^ #( 'method' 'run' )
]

{ #category : 'executing' }
MCPToolDebugWatch >> resultFor: request [

	^ self resultForWatch: ((MCPDebugWatchCommand
			    methods: (self methodReferencesIn: request)
			    variables: (request stringCollectionArgumentNamed: 'variable')
			    run: (request stringArgumentNamed: 'run'))
			   timeLimit: (request integerArgumentOrDefaultNamed: 'timeoutSeconds')
			   previewLimit: self evaluateTool resultPreviewCharacterLimit;
			   execute)
]

{ #category : 'private - results' }
MCPToolDebugWatch >> resultForWatch: aWatch [
	"How many values the probes recorded, then what the expression answered and each watched variable's values. An expression that did not end answers as evaluate answers such code."

	| hits |
	aWatch resultText ifNil: [ ^ self unendedResultFor: aWatch ].
	hits := aWatch recordedHits.
	^ self
		  successResultText: (String streamContents: [ :stream |
					   stream << (self textForCount: hits size noun: 'value') << ' recorded from '
					   << (self textForCount: aWatch targets size noun: 'probe') << '.' ])
		  data: (self dataFor: aWatch)
		  warnings: (self warningsFor: aWatch)
]

{ #category : 'metadata' }
MCPToolDebugWatch >> title [

	^ 'Watch Values'
]

{ #category : 'private - results' }
MCPToolDebugWatch >> unendedResultFor: aWatch [
	"Evaluate's answer for code that did not end, with the values the probes recorded until then, which are what the call is for. Without its advice to fork longer work: a fork would run once the probes are out."

	| answer details |
	answer := (self evaluateTool answerFor: aWatch evaluation) structuredContent.
	details := (answer at: #error) copy.
	aWatch evaluation ending = #stopped ifTrue: [ details removeKey: #hint ifAbsent: [ nil ] ].
	details at: #watched put: (self watchedFor: aWatch).
	^ self errorResultText: (answer at: #summary) details: details
]

{ #category : 'private - results' }
MCPToolDebugWatch >> warningsFor: aWatch [
	"What the expression raised on the way, as evaluate reports it, and a recording cut at its limit."

	| warnings |
	warnings := OrderedCollection new.
	aWatch evaluation ifNotNil: [ :evaluation | warnings addAll: evaluation warnings ].
	aWatch recordedHits size >= aWatch hitLimit ifTrue: [
			warnings add:
				(String streamContents: [ :stream | stream << 'Recording stopped at ' << aWatch hitLimit printString << ' values.' ]) ].
	^ warnings asArray
]

{ #category : 'private - results' }
MCPToolDebugWatch >> watchedFor: aWatch [
	"Several probes can watch one variable, since it may be assigned in several places. They read as one series, so what is being watched is stated once rather than on every value."

	| groups order |
	groups := Dictionary new.
	order := OrderedCollection new.
	aWatch targets doWithIndex: [ :target :index |
			| label |
			label := target at: #label.
			(groups includesKey: label) ifFalse: [
					order add: label.
					groups at: label put: {
							(#method -> (target at: #method)).
							(#watching -> (target at: #watching)).
							(#values -> OrderedCollection new) } asDictionary ] ].
	aWatch recordedHits do: [ :hit |
			| label |
			label := (aWatch targets at: hit key) at: #label.
			((groups at: label) at: #values) add: hit value ].
	^ order
		  collect: [ :label |
				  | group |
				  group := groups at: label.
				  group at: #values put: (group at: #values) asArray.
				  group ]
		  as: Array
]
