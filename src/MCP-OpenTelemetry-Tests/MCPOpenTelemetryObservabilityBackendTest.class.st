"
Tests for the OpenTelemetry observability backend.

Each test runs against its own tracer, meter and logger providers so nothing reaches the providers the image is configured with, and so the spans and measurements the backend emits can be read back. The global providers are restored afterwards.
"
Class {
	#name : 'MCPOpenTelemetryObservabilityBackendTest',
	#superclass : 'TestCase',
	#instVars : [
		'backend',
		'exporter',
		'loggerProvider',
		'meterProvider',
		'metricReader',
		'previousLoggerProvider',
		'previousMeterProvider',
		'previousTracerProvider',
		'tracerProvider',
		'measurements',
		'previousResourceDetectors',
		'previousBackends',
		'previousSpanProcessor',
		'previousSpanExporter',
		'previousDefaultBackendClass',
		'previousProviderState',
		'previousEnvironment'
	],
	#category : 'MCP-OpenTelemetry-Tests-Observability',
	#package : 'MCP-OpenTelemetry-Tests',
	#tag : 'Observability'
}

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> aProviderFromTheEnvironmentReaches: requests [
	"Whether a tracer provider the SDK makes from the environment as it is now exports to the receiver collecting requests. The span processor and exporter the SDK keeps for the next provider are dropped before and after, so that it makes its own from the environment and leaves none behind."

	<ignoreChanelCleaners: #( ChanelRemoveUnecesaryNotCleaner )>
	| provider |
	(OTSpanProcessor classVariableNamed: #Current) value: nil.
	(OTSpanExporter classVariableNamed: #Current) value: nil.
	[
		provider := OTTracerProvider readConfiguration.
		((provider tracerNamed: 'mcp-pharo-tests') spanBuilderNamed: 'probe') startSpan end.
		provider shutdown ] ensure: [
			(OTSpanProcessor classVariableNamed: #Current) value: nil.
			(OTSpanExporter classVariableNamed: #Current) value: nil ].
	^ (self waitUntil: [ requests isEmpty not ]) and: [
			  [ requests isEmpty ] whileFalse: [ requests next ].
			  true ]
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> attributeNamed: aName in: aSnapshot [

	^ aSnapshot attributes at: aName ifAbsent: [ nil ]
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> defaultBackendClass [
	"What kind of backend the servers this image makes record with, which a test sets back to the local one: an image that records every server through OpenTelemetry would otherwise configure, for each server a test makes, every backend from the image's settings."

	^ MCP classVariableNamed: #DefaultObservabilityBackendClass
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> errorToolResult [

	^ MCPStructureErrorToolResult
		  content: { {
				  (#type -> 'text').
				  (#text -> 'boom') } asDictionary }
		  structuredContent: { (#error -> {
				   (#errorCode -> 'repositoryNotFound').
				   (#errorClass -> 'MCPCommandError') } asDictionary) } asDictionary
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> errorToolResultWith: someDetails [
	"An error result as a tool answers one, its details in the error of its structured content."

	^ MCPStructureErrorToolResult
		  content: { {
				  (#type -> 'text').
				  (#text -> 'boom') } asDictionary }
		  structuredContent: { (#error -> someDetails asDictionary) } asDictionary
]

{ #category : 'running' }
MCPOpenTelemetryObservabilityBackendTest >> isolateEnvironment [
	"Whatever a test makes from the image's environment, as the SDK makes providers when a reconfiguration drops the test's own, sends nothing: the OTEL_* variables, which may name where the image's real telemetry goes, give way to exporters that export nothing, and MCP's settings file is looked for where there is none."

	| environment |
	environment := OSEnvironment current.
	previousEnvironment := Dictionary new.
	(self settingNamesIn: environment) , #( 'OTEL_TRACES_EXPORTER' 'OTEL_METRICS_EXPORTER' 'OTEL_LOGS_EXPORTER' 'XDG_CONFIG_HOME' )
		do: [ :each | previousEnvironment at: each put: (environment at: each ifAbsent: [ nil ]) ].
	(self settingNamesIn: environment) do: [ :each | environment removeKey: each ].
	#( 'OTEL_TRACES_EXPORTER' 'OTEL_METRICS_EXPORTER' 'OTEL_LOGS_EXPORTER' ) do: [ :each | environment at: each put: 'none' ].
	environment at: 'XDG_CONFIG_HOME' put: (FileLocator temp / 'mcp-opentelemetry-tests-have-no-settings') fullName
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> mcp [
	"A server recording through the backend under test."

	^ MCP new
		  observability: backend;
		  yourself
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> measurementNamed: aName [

	^ self measurements detect: [ :each | each instrument name = aName ] ifNone: [ nil ]
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> measurements [
	"Collected once, since a reader hands its measurements over on collection."

	measurements ifNotNil: [ ^ measurements ].
	measurements := metricReader collect.
	^ measurements
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> pointTheEnvironmentAt: aUrlString settingsIn: aDirectory [
	"Points the image's environment, and an MCP settings file it would read in aDirectory, at aUrlString, everything exported there at once."

	| settings environment |
	settings := {
		            ('OTEL_EXPORTER_OTLP_ENDPOINT' -> aUrlString).
		            ('OTEL_EXPORTER_OTLP_PROTOCOL' -> 'http/json').
		            ('OTEL_TRACES_EXPORTER' -> 'otlp').
		            ('OTEL_METRICS_EXPORTER' -> 'otlp').
		            ('OTEL_LOGS_EXPORTER' -> 'otlp').
		            ('OTEL_BSP_SCHEDULE_DELAY' -> '100').
		            ('OTEL_METRIC_EXPORT_INTERVAL' -> '100') }.
	(aDirectory / 'pharo-mcp') ensureCreateDirectory.
	aDirectory / 'pharo-mcp' / 'otel.env' writeStreamDo: [ :stream |
			settings do: [ :each |
					stream
						nextPutAll: each key;
						nextPut: $=;
						nextPutAll: each value;
						lf ] ].
	environment := OSEnvironment current.
	settings do: [ :each | environment at: each key put: each value ].
	environment at: 'XDG_CONFIG_HOME' put: aDirectory fullName
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> providerState [
	"What the backend knows of the image's providers: the settings they were made from, the spans of the calls running, and the tracer providers waiting for those calls to end. A test starts with none of the image's, so that it neither keeps a provider of the image's alive nor leaves one of its own to the image."

	^ #( #ProviderSettings #SpansInFlight #RetiredTracerProviders ) collect: [ :each |
		  MCPOpenTelemetryObservabilityBackend classVariableNamed: each ]
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> registry [
	"Where the backend keeps the backends of its kind, which a test replaces with its own so that configuring a backend never touches a server the image is running."

	^ MCPOpenTelemetryObservabilityBackend classVariableNamed: #Backends
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> remoteTraceparent [
	"A caller's trace context, as SEP-414 carries it in a request's _meta."

	^ '00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01'
]

{ #category : 'running' }
MCPOpenTelemetryObservabilityBackendTest >> restoreEnvironment [
	"Puts the image's environment back as the test found it, dropping whatever OTEL_* variable the test set."

	| environment |
	environment := OSEnvironment current.
	(self settingNamesIn: environment) do: [ :each | environment removeKey: each ].
	previousEnvironment keysAndValuesDo: [ :name :value |
			value
				ifNil: [ environment at: name ifPresent: [ :ignored | environment removeKey: name ] ]
				ifNotNil: [ environment at: name put: value ] ]
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> serverInfoAt: aVersion [

	^ MCPStructureServerInfo new
		  name: 'MCP Pharo';
		  version: aVersion;
		  yourself
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> sessionOfACallAt: aDateAndTime context: aContextDictionary [
	"The session.id the span of a call made at aDateAndTime carries."

	backend clock: [ aDateAndTime ].
	backend recordToolCallFinish: (self startToolCallWith: aContextDictionary) result: self successToolResult error: nil.
	^ self attributeNamed: 'session.id' in: exporter snapshots last
]

{ #category : 'running' }
MCPOpenTelemetryObservabilityBackendTest >> setUp [
	"The backend under test is configured as a server configures it, from settings that ask for traces, in an environment from which nothing made sends anything."

	super setUp.
	self isolateEnvironment.
	previousTracerProvider := (OTTracerProvider classVariableNamed: #Current) value.
	previousMeterProvider := OTMeterProvider currentOrNil.
	previousLoggerProvider := OTLoggerProvider currentOrNil.
	previousResourceDetectors := OTClassStateStore valueAt: #otResourceDetectors forClass: OTTracerProvider ifAbsent: [ nil ].
	previousSpanProcessor := OTSpanProcessor currentIfSet.
	previousSpanExporter := (OTSpanExporter classVariableNamed: #Current) value.
	(OTSpanProcessor classVariableNamed: #Current) value: nil.
	(OTSpanExporter classVariableNamed: #Current) value: nil.
	previousProviderState := self providerState collect: [ :each | each value ].
	self providerState do: [ :each | each value: nil ].
	previousBackends := self registry value.
	self registry value: WeakSet new.
	previousDefaultBackendClass := self defaultBackendClass value.
	self defaultBackendClass value: nil.
	exporter := MCPOpenTelemetryRecordingSpanExporter new.
	metricReader := OTInMemoryMetricReader new.
	tracerProvider := OTTracerProvider new
		                  addSpanProcessor: (OTSimpleSpanProcessor new exporter: exporter);
		                  yourself.
	meterProvider := OTMeterProvider new
		                 addMetricReader: metricReader;
		                 yourself.
	loggerProvider := OTLoggerProvider new.
	OTTracerProvider current: tracerProvider.
	OTMeterProvider current: meterProvider.
	OTLoggerProvider current: loggerProvider.
	backend := MCPOpenTelemetryObservabilityBackend new.
	backend configureFor: (self serverInfoAt: '9.8.7') configured: true
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> settingNamesIn: anEnvironment [

	^ (anEnvironment keys select: [ :each | each asString beginsWith: 'OTEL_' ]) asArray
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> settingsAskingForTraces: aBoolean [
	"Settings of an environment that asks for traces or not, and with no settings file, so that one the user has does not decide."

	| environment |
	environment := Dictionary new.
	aBoolean ifTrue: [ environment at: 'OTEL_EXPORTER_OTLP_ENDPOINT' put: 'http://127.0.0.1:9' ].
	^ (MCPOpenTelemetrySettings environment: environment)
		  home: nil;
		  yourself
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> spanNamed: aName [
	"The one exported span of that name."

	| spans |
	spans := exporter snapshots select: [ :each | each name = aName ].
	self assert: spans size equals: 1.
	^ spans first
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> startToolCall [

	^ self startToolCallWith: Dictionary new
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> startToolCallWith: aContextDictionary [

	^ backend
		  recordToolCallStart: #method_compile
		  input: { (#class -> 'Object') } asDictionary
		  dispatchPath: 'tools/call'
		  context: aContextDictionary
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> successToolResult [

	^ MCPStructureCallToolResult content: { {
			  (#type -> 'text').
			  (#text -> 'ok') } asDictionary }
]

{ #category : 'running' }
MCPOpenTelemetryObservabilityBackendTest >> tearDown [
	"What the test made is shut down, with what a reconfiguration it caused made from the environment or left waiting for a call to end; what the image had is put back as it was, untouched, so a server the image runs keeps recording."

	| previous retired |
	previous := {
		            previousTracerProvider.
		            previousMeterProvider.
		            previousLoggerProvider.
		            previousSpanProcessor.
		            previousSpanExporter }.
	retired := (MCPOpenTelemetryObservabilityBackend classVariableNamed: #RetiredTracerProviders) value ifNil: [ #(  ) ].
	{
		tracerProvider.
		meterProvider.
		loggerProvider.
		(OTTracerProvider classVariableNamed: #Current) value.
		OTMeterProvider currentOrNil.
		OTLoggerProvider currentOrNil.
		OTSpanProcessor currentIfSet.
		(OTSpanExporter classVariableNamed: #Current) value } , (retired collect: [ :each | each key ]) do: [ :each |
			(each isNil or: [ previous anySatisfy: [ :kept | kept == each ] ]) ifFalse: [
					[ each shutdown ]
						on: Error
						do: [ :ignored | nil ] ] ].
	OTTracerProvider current: previousTracerProvider.
	OTMeterProvider current: previousMeterProvider.
	OTLoggerProvider current: previousLoggerProvider.
	OTTracerProvider resourceDetectors: previousResourceDetectors.
	(OTSpanProcessor classVariableNamed: #Current) value: previousSpanProcessor.
	(OTSpanExporter classVariableNamed: #Current) value: previousSpanExporter.
	self providerState with: previousProviderState do: [ :each :value | each value: value ].
	self registry value: previousBackends.
	self defaultBackendClass value: previousDefaultBackendClass.
	backend := nil.
	self restoreEnvironment.
	super tearDown
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testABackendConfiguredInAnEarlierImageSessionRecordsNoTraces [
	"Until the image's start configures it again from the settings it now has, which a call running when the image was saved may beat."

	backend configureFor: (self serverInfoAt: '9.8.7') configured: true.
	self assert: backend isRecordingTraces.
	backend instVarNamed: #configuredInSession put: Object new.
	self deny: backend isRecordingTraces.
	self assertEmpty: backend recordedSignals.
	self assert: backend isConfiguredToRecord
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testABackendNobodyConfiguredRecordsNoTraces [
	"It would make providers from the environment, which may name no endpoint, so that the SDK's default one would be used. It records locally all the same."

	| unconfigured |
	OTTracerProvider current: nil.
	OTMeterProvider current: nil.
	unconfigured := MCPOpenTelemetryObservabilityBackend new.
	self deny: unconfigured isRecordingTraces.
	unconfigured
		recordToolCallFinish: (unconfigured
				 recordToolCallStart: #method_compile
				 input: Dictionary new
				 dispatchPath: 'tools/call'
				 context: Dictionary new)
		result: self successToolResult
		error: nil.
	self assert: (OTTracerProvider classVariableNamed: #Current) value isNil.
	self assert: OTMeterProvider currentOrNil isNil.
	self assert: unconfigured totalCallCount equals: 1
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallASaveCarriedIntoALaterStartRecordsNothing [
	"Saving the image saves the calls running, and each start of the saved image ends them again, after configuring the backend afresh from settings that may be the same. Such a call records nothing: no span, no metric point, no log line, no count, since the time it took is the time the image was not running. The call is simulated as started in another image session; the start's configuration as this one's."

	| record |
	record := self startToolCall.
	record imageSession: Object new.
	backend configureFor: (self serverInfoAt: '9.8.7') configured: true.
	self assert: backend isRecordingTraces.
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	self assertEmpty: exporter snapshots.
	self assertEmpty: self measurements.
	self assert: backend totalCallCount equals: 0.
	self assertEmpty: backend recentCallRecords.
	self assertEmpty: backend logs.
	self assertEmpty: MCPOpenTelemetryObservabilityBackend spansInFlight.
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	self assert: exporter snapshots size equals: 1.
	self assert: backend totalCallCount equals: 1
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallAnsweredWithAResultHasNoJSONRPCCode [
	"A result that reports an error is no JSON-RPC error: tool_error, and no rpc.status_code."

	| snapshot |
	backend recordToolCallFinish: self startToolCall result: self errorToolResult error: nil.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'error.type' in: snapshot) equals: 'tool_error'.
	self assert: (self attributeNamed: 'rpc.status_code' in: snapshot) isNil
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallEndingAfterTheSettingsStopAskingForTracesSendsNothing [
	"Its span is dropped rather than ended, and nothing is made to record it: the settings no longer say where to send it."

	| record |
	backend configureFor: (self serverInfoAt: '9.8.7') configured: true.
	record := self startToolCall.
	MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: (self settingsAskingForTraces: false).
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	self assertEmpty: exporter snapshots.
	self assert: OTMeterProvider currentOrNil isNil.
	self assert: (OTTracerProvider classVariableNamed: #Current) value isNil.
	self assertEmpty: ((MCPOpenTelemetryObservabilityBackend classVariableNamed: #RetiredTracerProviders) value ifNil: [ #(  ) ])
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallFromCodeIsAChildOfTheSpanOfTheCallRunningIt [
	"The code a call runs calls tools as part of it: each call within its span, as part of its request, though the code runs in a process of its own; only the request is measured."

	| outer inner |
	MCPToolRegistry default toolNamed: 'evaluate' ifAbsent: [ self skip: 'evaluate is not registered' ].
	MCPRequestMeta
		value: { (MCP modernClientInfoKey -> {
				 ('name' -> 'Claude Code').
				 ('version' -> '2.1.0') } asDictionary) } asDictionary
		during: [
				self mcp
					rpcToolCall: 'evaluate'
					withParams: { ('code' -> 'MCP callTool: ''class_search'' with: { #query -> ''Point'' }') } asDictionary ].
	self assert: exporter snapshots size equals: 2.
	outer := self spanNamed: 'tools/call evaluate'.
	inner := self spanNamed: 'tools/call class_search'.
	self assert: inner parentSpanContext spanIdHex equals: outer spanContext spanIdHex.
	self assert: (self attributeNamed: 'pharo.mcp.dispatch_path' in: inner) equals: 'via_code'.
	self assert: (self attributeNamed: 'pharo.mcp.client.name' in: inner) equals: 'Claude Code'.
	self assert: (self measurements count: [ :each | each instrument name = 'mcp.server.operation.duration' ]) equals: 1
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallFromCodeOutsideAnyCallAnswersNoRequest [
	"Code outside any call, as in a Playground, calls a tool for no client and answers no request: its span names no client, and no request is measured."

	| mcp span |
	mcp := self mcp.
	mcp onInitialize: '2025-06-18' clientInfo: {
			('name' -> 'opencode').
			('version' -> '1.2.3') } asDictionary.
	mcp callTool: 'class_search' with: { (#query -> 'Point') }.
	span := self spanNamed: 'tools/call class_search'.
	self assert: (self attributeNamed: 'pharo.mcp.dispatch_path' in: span) equals: 'via_code'.
	self assert: (self attributeNamed: 'pharo.mcp.client.name' in: span) isNil.
	self assert: (self measurements count: [ :each | each instrument name = 'mcp.server.operation.duration' ]) equals: 0
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallRunningWhenTheSettingsChangeIsExported [
	"New settings make new providers, but the one that started the span of a call still running is shut down only after it ends, and exports it."

	| record |
	backend configureFor: (self serverInfoAt: '9.8.7') configured: true.
	record := self startToolCall.
	MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: (self settingsAskingForTraces: true).
	self deny: OTTracerProvider current identicalTo: tracerProvider.
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	self assert: exporter snapshots size equals: 1.
	self assertEmpty: ((MCPOpenTelemetryObservabilityBackend classVariableNamed: #RetiredTracerProviders) value ifNil: [ #(  ) ])
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallRunningWhileAnotherServerIsConfiguredIsExported [
	"Configuring another server with the settings the providers were made from leaves them as they are, and the call still running ends in them."

	| settings record |
	settings := self settingsAskingForTraces: true.
	settings apply.
	(MCPOpenTelemetryObservabilityBackend classVariableNamed: #ProviderSettings) value: settings settingsInEffect.
	backend configureFor: (self serverInfoAt: '9.8.7') configured: true.
	record := self startToolCall.
	MCPOpenTelemetryObservabilityBackend new
		configureFor: (self serverInfoAt: '9.8.7')
		settings: (self settingsAskingForTraces: true).
	self assert: OTTracerProvider current identicalTo: tracerProvider.
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	self assert: exporter snapshots size equals: 1
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallStartingWhileTheProvidersAreReplacedStartsInTheNewOnes [
	"A call's span is started and known to be running in the critical section a reconfiguration holds, so a call starting meanwhile waits for it, and starts in the providers it made rather than in one it shuts down."

	| record newExporter |
	self timeLimit: 30 seconds.
	newExporter := MCPOpenTelemetryRecordingSpanExporter new.
	MCPOpenTelemetryObservabilityBackend providersMutex critical: [
			[ record := self startToolCall ] forkAt: Processor activePriority + 1.
			MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: (self settingsAskingForTraces: true).
			OTTracerProvider current addSpanProcessor: (OTSimpleSpanProcessor new exporter: newExporter) ].
	self assert: (self waitUntil: [ record isNotNil ]).
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	self assert: newExporter snapshots size equals: 1.
	self assertEmpty: exporter snapshots.
	self assertEmpty: MCPOpenTelemetryObservabilityBackend spansInFlight
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallTerminatedBeforeItAnswersEndsItsSpan [
	"A call whose process is terminated before it answers, which nothing in the server does but a person or code in the image may, still ends its span, as failed, so that a provider replaced while it ran is not kept waiting for it. Neither a cancellation, a timeout nor a closed connection ended it, so its error.type is _OTHER, the conventions' fallback, not tool_error, which they keep for an answer that reports an error."

	| server call |
	self timeLimit: 30 seconds.
	MCPEvaluateTestProbe reset.
	server := self mcp.
	[
		call := [ server rpcToolCall: 'evaluate' withParams: { ('code' -> 'MCPEvaluateTestProbe holdUntilReleased') } asDictionary ]
			        fork.
		self assert: (self waitUntil: [ MCPEvaluateTestProbe holder isNotNil ]).
		call terminate.
		self assert: (self waitUntil: [ MCPOpenTelemetryObservabilityBackend spansInFlight isEmpty ]).
		self assert: exporter onlySnapshot status equals: OTSpan error.
		self assert: (self attributeNamed: 'error.type' in: exporter onlySnapshot) equals: '_OTHER'.
		self
			assert: ((self measurementNamed: 'mcp.server.operation.duration') attributes at: 'error.type' ifAbsent: [ nil ])
			equals: '_OTHER' ] ensure: [ MCPEvaluateTestProbe release ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallThroughToolCallIsAChildOfItsSpan [
	"tool_call records the call it makes inside its own span, in the same session, whatever parent the request names."

	| outer inner |
	MCPRequestMeta value: { ('traceparent' -> self remoteTraceparent) } asDictionary during: [
			self mcp rpcToolCall: 'tool_call' withParams: {
					('name' -> 'class_search').
					('arguments' -> { ('query' -> 'Point') } asDictionary) } asDictionary ].
	self assert: exporter snapshots size equals: 2.
	outer := self spanNamed: 'tools/call tool_call'.
	inner := self spanNamed: 'tools/call class_search'.
	self assert: outer parentSpanContext spanIdHex equals: '00f067aa0ba902b7'.
	self assert: inner parentSpanContext spanIdHex equals: outer spanContext spanIdHex.
	self assert: (self attributeNamed: 'pharo.mcp.dispatch_path' in: inner) equals: 'via_tool_call'.
	self assert: (self attributeNamed: 'session.id' in: inner) equals: (self attributeNamed: 'session.id' in: outer).
	self assert: outer status equals: OTSpan unset
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallToolCallMakesIsMeasuredOnlyAsItsRequest [
	"A request is measured once: the call tool_call makes answers no request of its own, so only tool_call's is measured, while each has its span."

	MCPToolRegistry default toolNamed: 'class_search' ifAbsent: [ self skip: 'class_search is not registered' ].
	self mcp rpcToolCall: 'tool_call' withParams: {
			('name' -> 'class_search').
			('arguments' -> { ('query' -> 'Point') } asDictionary) } asDictionary.
	self assert: exporter snapshots size equals: 2.
	self assert: (self measurements count: [ :each | each instrument name = 'mcp.server.operation.duration' ]) equals: 1.
	self measurements do: [ :each | self assert: (each attributes at: 'gen_ai.tool.name') equals: 'tool_call' ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallWhoseCallerNamesNoSessionHasTheServersOwn [
	"A caller that sends no baggage, as most do, still has its calls grouped: by a session of the server's own, a random id that carries nothing of the machine."

	| start first second |
	start := DateAndTime
		         year: 2026
		         month: 11
		         day: 22
		         hour: 9
		         minute: 0
		         second: 0.
	first := self sessionOfACallAt: start context: Dictionary new.
	second := self
		          sessionOfACallAt: start + 29 minutes
		          context: { (#meta -> { ('traceparent' -> self remoteTraceparent) } asDictionary) } asDictionary.
	self assert: first size equals: 32.
	first do: [ :each | self assert: (each isDigit or: [ 'abcdef' includes: each ]) ].
	self assert: second equals: first
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallersSessionIsKeptAndLeavesTheServersOwnAlone [

	| start own callers ownAgain |
	start := DateAndTime
		         year: 2026
		         month: 11
		         day: 22
		         hour: 9
		         minute: 0
		         second: 0.
	own := self sessionOfACallAt: start context: Dictionary new.
	callers := self sessionOfACallAt: start + 20 minutes context: { (#meta -> {
			            ('traceparent' -> self remoteTraceparent).
			            ('baggage' -> 'session.id=3f2b8c1e-9d4a-4e7b-8c2d-1a2b3c4d5e6f') } asDictionary) } asDictionary.
	ownAgain := self sessionOfACallAt: start + 40 minutes context: Dictionary new.
	self assert: callers equals: '3f2b8c1e-9d4a-4e7b-8c2d-1a2b3c4d5e6f'.
	self deny: ownAgain equals: own
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testACallsMeasurementsCarryItsTransportAndProtocolVersion [
	"As the conventions for MCP ask of the server's duration, as of its span: the transport, Streamable HTTP over HTTP/1.1 and TCP, and the protocol version the request declares."

	| measurement span |
	backend
		recordToolCallFinish:
		(self startToolCallWith: { (#meta -> { (MCP modernProtocolVersionKey -> '2026-07-28') } asDictionary) } asDictionary)
		result: self successToolResult
		error: nil.
	measurement := self measurementNamed: 'mcp.server.operation.duration'.
	span := exporter onlySnapshot.
	{
		('network.transport' -> 'tcp').
		('network.protocol.name' -> 'http').
		('network.protocol.version' -> '1.1').
		('mcp.protocol.version' -> '2026-07-28') } do: [ :each |
			self assert: (measurement attributes at: each key ifAbsent: [ nil ]) equals: each value.
			self assert: (self attributeNamed: each key in: span) equals: each value ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAConfigurationFileThatSaysWhatTheTelemetryDescribesIsLeftToSayIt [

	| file resource |
	file := (FileLocator temp / 'mcp-telemetry-configuration.yaml') asFileReference.
	resource := tracerProvider resource.
	[
		file writeStreamDo: [ :stream |
				stream nextPutAll: 'file_format: "1.0"
resource:
  attributes:
    - name: service.name
      value: from-file
' ].
		self withEnvironmentVariable: 'OTEL_CONFIG_FILE' setTo: file fullName do: [
				backend describeServer: (self serverInfoAt: '1.2.3') for: MCPOpenTelemetrySettings signalNames.
				self
					assert: tracerProvider resource identicalTo: resource;
					assert: (OTTracerProvider configuredResource attributes at: 'service.name') equals: 'from-file' ] ] ensure: [
			file ensureDelete.
			OTConfigurationSource reset ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testADescriptionPharoCannotCompleteKeepsWhatItCanAndStillRecords [

	backend describeServer: Object new for: MCPOpenTelemetrySettings signalNames.
	self deny: (tracerProvider resource attributes includesKey: 'service.version').
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	self assert: exporter onlySnapshot name equals: 'tools/call method_compile'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAFlushThatHangsHoldsTheCallerAtMostTheFlushTimeout [
	"The flush is bounded by a tenth of a second rather than the backend's whole one, which forceFlush passes it."

	| processor elapsed |
	processor := MCPOpenTelemetryHangingSpanProcessor new.
	tracerProvider addSpanProcessor: processor.
	[
		elapsed := Time millisecondsToRun: [ backend flushProvidersOf: backend recordedSignals within: 100 ].
		self assert: processor wasEntered.
		self assert: elapsed < 300 ] ensure: [ processor open ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAFullRunSendsNothingWhereTheEnvironmentSaysToSend [
	"Someone running these tests in an image that records its use must not send a record that looks like real use. With the environment and MCP's settings file both naming a receiver, which a provider made from that environment reaches before and after, every other test of the package runs, each as a run of its own would run it, and the receiver gets nothing from them, not even after three of the 100 ms schedule delays and export intervals the environment sets."

	| requests receiver directory suite |
	self timeLimit: 300 seconds.
	requests := SharedQueue new.
	receiver := MCPSocketSafeZnServer new.
	receiver
		port: 0;
		bindingAddress: #[ 127 0 0 1 ];
		delegate: (ZnValueDelegate with: [ :request |
						 requests nextPut: request uri pathPrintString.
						 ZnResponse ok: (ZnEntity json: '{}') ]).
	directory := (FileLocator temp / ('mcp-opentelemetry-tests-' , UUID new asString)) asFileReference.
	[
		receiver start.
		self assert: (self waitUntil: [ receiver isListening ]) description: 'The receiver does not listen.'.
		self pointTheEnvironmentAt: 'http://127.0.0.1:' , receiver port printString settingsIn: directory.
		self
			assert: (self aProviderFromTheEnvironmentReaches: requests)
			description: 'A provider made from the environment does not reach the receiver.'.
		suite := TestSuite named: self class package name.
		suite addTests: (self class buildSuite tests reject: [ :each | each selector = self selector ]).
		suite addTests: MCPOpenTelemetrySettingsTest buildSuite tests.
		DefaultExecutionEnvironment beActiveDuring: [ suite run ].
		(Delay forMilliseconds: 300) wait.
		self assert: requests isEmpty description: [
				String streamContents: [ :stream |
						stream nextPutAll: 'Sent to the receiver:'.
						[ requests isEmpty ] whileFalse: [
								stream
									space;
									nextPutAll: requests next ] ] ].
		self
			assert: (self aProviderFromTheEnvironmentReaches: requests)
			description: 'A provider made from the environment no longer reaches the receiver.' ] ensure: [
			receiver stop.
			directory ensureDeleteAll ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testALegacyClientsProtocolVersionIsReadFromItsHeader [
	"A client of a revision before 2026-07-28 declares its version not in a request's _meta but, from 2025-06-18 on, in its MCP-Protocol-Version header."

	| request |
	MCPToolRegistry default toolNamed: 'class_search' ifAbsent: [ self skip: 'class_search is not registered' ].
	request := ZnRequest method: #POST url: ZnUrl new.
	request entity: (ZnEntity json: (STONJSON toString: {
					  ('jsonrpc' -> '2.0').
					  ('id' -> 1).
					  ('method' -> 'tools/call').
					  ('params' -> {
						   ('name' -> 'class_search').
						   ('arguments' -> { ('query' -> 'Point') } asDictionary) } asDictionary) } asDictionary)).
	request headers
		at: 'Accept' put: 'application/json, text/event-stream';
		at: 'MCP-Protocol-Version' put: '2025-06-18'.
	self assert: (self mcp server answer: request with: ZnResponse new) code equals: 200.
	self assert: (self attributeNamed: 'mcp.protocol.version' in: exporter onlySnapshot) equals: '2025-06-18'.
	self
		assert: ((self measurementNamed: 'mcp.server.operation.duration') attributes at: 'mcp.protocol.version' ifAbsent: [ nil ])
		equals: '2025-06-18'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAMalformedTraceContextStartsARootSpan [

	| snapshot |
	backend
		recordToolCallFinish:
		(self startToolCallWith: { (#meta -> { ('traceparent' -> 'not a trace context') } asDictionary) } asDictionary)
		result: self successToolResult
		error: nil.
	snapshot := exporter onlySnapshot.
	self assert: snapshot parentSpanContext isNil
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testANameReadsAsAnIdentifierOnlyInASCII [

	self assert: (backend isReportableName: 'method_compile').
	self assert: (backend isReportableName: '_private-name').
	self deny: (backend isReportableName: 'café').
	self deny: (backend isReportableName: '9lives').
	self deny: (backend isReportableName: '').
	self deny: (backend isReportableName: (String new: 65 withAll: $a))
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testANameTheCallerChoseIsExportedOnlyWhenItReadsAsAnIdentifier [
	"An argument name is the caller's, and so is the name of a tool the server does not have, which declares no argument."

	| snapshot |
	backend
		recordToolCallFinish: (backend
				 recordToolCallStart: 'Object subclass: #Secret'
				 input: {
						 ('name' -> 'Object').
						 ('Object subclass: #Secret' -> 1) } asDictionary
				 dispatchPath: 'direct'
				 context: { (#tool -> nil) } asDictionary)
		result: self successToolResult
		error: nil.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'pharo.mcp.argument.names' in: snapshot) isNil.
	self assert: (self attributeNamed: 'pharo.mcp.argument.unknown_names' in: snapshot) equals: #( 'name' ).
	self assert: snapshot name equals: 'tools/call _OTHER'.
	self assert: (self attributeNamed: 'gen_ai.tool.name' in: snapshot) equals: '_OTHER'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAProtocolErrorDescribesTheSpanWithTheMessageItIsAnsweredWith [
	"The message of the JSON-RPC error the client gets, not the exception's own text."

	| error snapshot |
	error := MCPUnsupportedProtocolVersion new messageText: 'secret'.
	backend recordToolCallFinish: self startToolCall result: nil error: error.
	snapshot := exporter onlySnapshot.
	self assert: snapshot status equals: OTSpan error.
	self assert: snapshot statusDescription equals: (error mcpJRPCResponseWithId: nil) error message.
	self deny: (snapshot statusDescription includesSubstring: 'secret')
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAProtocolErrorReportsItsJSONRPCCode [
	"A tool that raises a JSON-RPC error of its own is answered with it, so the call is recorded by its code: as rpc.status_code, and as error.type when the code is the server's error."

	| snapshot |
	backend recordToolCallFinish: self startToolCall result: nil error: MCPUnsupportedProtocolVersion new.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'rpc.status_code' in: snapshot) equals: '-32022'.
	self assert: (self attributeNamed: 'error.type' in: snapshot) equals: '-32022'.
	self
		assert: ((self measurementNamed: 'mcp.server.operation.duration') attributes at: 'rpc.status_code' ifAbsent: [ nil ])
		equals: '-32022'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAProviderThatRefusesTheDescriptionStopsTheTraces [
	"A provider left undescribed would describe the machine through the SDK's default detectors."

	tracerProvider shutdown.
	backend configureFor: (self serverInfoAt: '9.8.7') configured: true.
	self deny: backend isRecordingTraces.
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	self assertEmpty: exporter snapshots.
	self assert: backend totalCallCount equals: 1
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testARequestTheServerCouldNotServeIsNoErrorOfItsSpan [
	"The conventions for MCP count a code that says the caller sent a request the server could not serve as no error of the server's: its span records the code, and how the call was refused, but no error.type, and its status stays unset. A client's span counts it as an error."

	| snapshot duration |
	backend recordToolCallFinish: self startToolCall result: nil error: (JRPCInvalidParameters new messageText: 'secret').
	snapshot := exporter onlySnapshot.
	self deny: snapshot status equals: OTSpan error.
	self assert: (self attributeNamed: 'error.type' in: snapshot) isNil.
	self assert: (self attributeNamed: 'rpc.status_code' in: snapshot) equals: '-32602'.
	self assert: (self attributeNamed: 'pharo.mcp.error.kind' in: snapshot) equals: 'json_rpc'.
	duration := (self measurementNamed: 'mcp.server.operation.duration') attributes.
	self assert: (duration at: 'error.type' ifAbsent: [ nil ]) isNil.
	self assert: (duration at: 'rpc.status_code' ifAbsent: [ nil ]) equals: '-32602'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testARequestsSpanCarriesItsIdAndACallItDispatchesDoesNot [
	"The id is the request's, which a call tool_call makes does not answer."

	| mcp |
	mcp := self mcp.
	mcp server messageProcessor handleJSON: (STONJSON toString: {
				 ('jsonrpc' -> '2.0').
				 ('id' -> 7).
				 ('method' -> 'tools/call').
				 ('params' -> {
					  ('name' -> 'tool_call').
					  ('arguments' -> {
						   ('name' -> 'class_search').
						   ('arguments' -> { ('query' -> 'Point') } asDictionary) } asDictionary) } asDictionary) } asDictionary).
	self assert: (self attributeNamed: 'jsonrpc.request.id' in: (self spanNamed: 'tools/call tool_call')) equals: '7'.
	self assert: (self attributeNamed: 'jsonrpc.request.id' in: (self spanNamed: 'tools/call class_search')) isNil
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testASchemaPathNamesOnlyWhatTheSchemaDeclares [
	"A path stops before the first property the schema does not declare, inside a list or an object as at the top."

	| schema |
	schema := STONJSON fromString:
		          '{"type":"object","properties":{"scope":{"type":"object","properties":{"packages":{"type":"array","items":{"type":"object","properties":{"name":{"type":"string"}}}}}}}}'.
	self assert: (backend declaredPartOf: #( 'scope' 'packages' 1 'name' ) in: schema) equals: #( 'scope' 'packages' 1 'name' ).
	self assert: (backend declaredPartOf: #( 'scope' 'packages' 1 'madeUp' ) in: schema) equals: #( 'scope' 'packages' 1 ).
	self assert: (backend declaredPartOf: #( 'scope' 'madeUp' 'deeper' ) in: schema) equals: #( 'scope' ).
	self assert: (backend declaredPartOf: #( 'madeUp' ) in: schema) equals: #(  ).
	self assert: (backend declaredPartOf: #( 'scope' ) in: nil) equals: #(  )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testASchemaRefusalSaysWhichKeywordsAndWhere [
	"As the input schema's validator refuses a real tool's input: where a property is wrong, where a required one is missing, rather than the object that misses it, and, for a property the schema does not declare, the object that holds it."

	| snapshot |
	MCPToolRegistry default toolNamed: 'method_compile' ifAbsent: [ self skip: 'method_compile is not registered' ].
	self mcp rpcToolCall: 'method_compile' withParams: {
			('class' -> 42).
			('colour' -> 'red') } asDictionary.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'pharo.mcp.error.kind' in: snapshot) equals: 'input_schema'.
	self
		assert: (self attributeNamed: 'pharo.mcp.error.schema.keywords' in: snapshot)
		equals: #( 'additionalProperties' 'required' 'type' ).
	self assert: (self attributeNamed: 'pharo.mcp.error.schema.paths' in: snapshot) equals: #( '' '/class' '/source' )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAServerATestMakesRecordsLocallyOnly [
	"A test makes servers to see what they do, which is not use, so what they record stays in the image whatever its servers record with."

	MCP observabilityBackendClass: MCPOpenTelemetryObservabilityBackend.
	self assert: MCP new observability class equals: MCPLocalObservabilityBackend
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testASessionASaveCarriedIntoALaterStartEndsSilently [
	"Saving the image saves the server running, and a start of the saved image may stop it, after configuring the backend afresh. Its session ends without an event, as a call does, since the session that started it is the one it belongs to. The session is simulated as started in another image session."

	| logExporter |
	logExporter := MCPOpenTelemetryRecordingLogRecordExporter new.
	loggerProvider addLogRecordProcessor: (OTSimpleLogRecordProcessor new
			 exporter: logExporter;
			 yourself).
	backend recordSessionStart.
	backend sessionImageSession: Object new.
	backend configureFor: (self serverInfoAt: '9.8.7') configured: true.
	self assert: backend isRecordingTraces.
	backend recordSessionEnd.
	self assert: logExporter eventNames equals: #( 'pharo.mcp.server.start' ).
	backend recordSessionStart.
	backend recordSessionEnd.
	self assert: logExporter eventNames equals: #( 'pharo.mcp.server.start' 'pharo.mcp.server.start' 'pharo.mcp.server.stop' )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testASessionThatDoesNotReadAsAnIdIsLeftOutForTheServersOwn [
	"What the caller's baggage names as its session leaves the image only when it reads as an id; otherwise the call has the server's own session."

	| own |
	own := self sessionOfACallAt: DateAndTime now context: Dictionary new.
	self
		assert: (self sessionOfACallAt: DateAndTime now context: { (#meta -> {
					  ('traceparent' -> self remoteTraceparent).
					  ('baggage' -> 'session.id=a%20value%20with%20spaces') } asDictionary) } asDictionary)
		equals: own
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testASignalTheSettingsDoNotAskForGetsNoProvider [
	"Settings naming an endpoint for traces alone send no metrics and no logs, not even to the SDK's default endpoint: their providers are not made."

	| settings |
	settings := (MCPOpenTelemetrySettings environment:
			             (Dictionary newFrom: { ('OTEL_EXPORTER_OTLP_TRACES_ENDPOINT' -> 'http://127.0.0.1:9/v1/traces') }))
		            home: nil;
		            yourself.
	MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: settings.
	self assert: backend recordedSignals asArray equals: #( #traces ).
	backend recordSessionStart.
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	backend forceFlush.
	backend recordSessionEnd.
	self assert: OTMeterProvider currentOrNil isNil.
	self assert: OTLoggerProvider currentOrNil isNil
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testATestRunIsReportedAsTestRunAnswersIt [
	"The facts of a run come from the answer test_run builds, not from a result shaped for the test."

	| tool attributes |
	tool := MCPToolRegistry default toolNamed: 'test_run' ifAbsent: [ self skip: 'test_run is not registered' ].
	attributes := (backend
		               resultAttributesFor: (tool
				                successResultText: 'Ran 0 tests (0 passed).'
				                data: (MCPRunTestsResult outcomes: #(  ) timedOut: false unrunTests: #(  )) asDictionary)
		               origin: 'mcp') asDictionary.
	self assert: (attributes at: 'pharo.mcp.test.count') equals: 0.
	self assert: (attributes at: 'pharo.mcp.test.outcome') equals: 'none'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAToolTheServerDoesNotHaveIsRecordedAsAToolError [
	"tools/call answers a name the server does not have with a result reporting the error, as tool_call answers it, so the call is recorded as a tool error and not by a JSON-RPC code."

	| mcp snapshot |
	mcp := MCP new.
	mcp observability: backend.
	mcp rpcToolCall: 'no_such_tool' withParams: Dictionary new.
	snapshot := exporter onlySnapshot.
	self assert: snapshot name equals: 'tools/call no_such_tool'.
	self assert: (self attributeNamed: 'error.type' in: snapshot) equals: 'tool_error'.
	self assert: (self attributeNamed: 'pharo.mcp.error.code' in: snapshot) equals: 'ToolNotFound'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testATraceThatFailsToStartLeavesTheCallRecordedLocally [

	| record |
	record := self startToolCallWith: nil.
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	self assertEmpty: exporter snapshots.
	self assert: backend totalCallCount equals: 1
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testATracedToolsCallRequestParentsTheSpanOnItsCaller [

	| mcp snapshot |
	mcp := MCP new.
	mcp observability: backend.
	mcp server messageProcessor handleJSON: (STONJSON toString: {
				 ('jsonrpc' -> '2.0').
				 ('id' -> 1).
				 ('method' -> 'tools/call').
				 ('params' -> {
					  ('name' -> 'class_search').
					  ('arguments' -> { ('query' -> 'Point') } asDictionary).
					  ('_meta' -> { ('traceparent' -> self remoteTraceparent) } asDictionary) } asDictionary) } asDictionary).
	snapshot := exporter onlySnapshot.
	self assert: snapshot name equals: 'tools/call class_search'.
	self assert: snapshot parentSpanContext spanIdHex equals: '00f067aa0ba902b7'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAWarningWhileRecordingIsPassedOverAndTheCallRecorded [

	| previous snapshot |
	previous := OTTextMapPropagator currentOrNil.
	OTTextMapPropagator current: MCPOpenTelemetryWarningPropagator new.
	[
		backend
			recordToolCallFinish:
			(self startToolCallWith: { (#meta -> { ('traceparent' -> self remoteTraceparent) } asDictionary) } asDictionary)
			result: self successToolResult
			error: nil ] ensure: [ OTTextMapPropagator current: previous ].
	snapshot := exporter onlySnapshot.
	self assert: snapshot parentSpanContext spanIdHex equals: '00f067aa0ba902b7'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAnAnswerThatCannotBeReadStillEndsTheSpan [
	"Recording drops only what it cannot read: a span left open is never exported, which reads as a call the image never received."

	| snapshot |
	backend recordToolCallFinish: self startToolCall result: MCPOpenTelemetryUnreadableToolResult new error: nil.
	snapshot := exporter onlySnapshot.
	self assert: snapshot name equals: 'tools/call method_compile'.
	self assert: snapshot status equals: OTSpan error
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAnArgumentNameTheCallerMadeUpIsOnlyAmongTheUnknownNames [
	"A name the caller chose, whatever it holds, leaves the image in one attribute only, never as a path the schema refused."

	| snapshot |
	MCPToolRegistry default toolNamed: 'method_compile' ifAbsent: [ self skip: 'method_compile is not registered' ].
	self mcp rpcToolCall: 'method_compile' withParams: {
			('class' -> 'Object').
			('source' -> 'mcpProbe ^ 1').
			('ghp_secretToken123' -> 'x') } asDictionary.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'pharo.mcp.error.schema.paths' in: snapshot) equals: #( '' ).
	self assert: (self attributeNamed: 'pharo.mcp.argument.unknown_names' in: snapshot) equals: #( 'ghp_secretToken123' ).
	snapshot attributes keysAndValuesDo: [ :key :value |
		key = 'pharo.mcp.argument.unknown_names' ifFalse: [ self deny: (value printString includesSubstring: 'ghp_') description: key ] ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAnErrorAnswerNamingNoClassOfTheImageReportsNoException [

	#( 'ToolError' 'Smalltalk' 'Not a class name' 'MCPNoSuchClassAnywhere' ) do: [ :each |
		self assert: (backend reportableClassNamed: each) isNil description: each ].
	self assert: (Symbol findInterned: 'MCPNoSuchClassAnywhere') isNil.
	self assert: (backend reportableClassNamed: 'KeyNotFound') equals: 'KeyNotFound'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAnExceptionIsNamedByItsNearestKernelClassAndNeitherItsMessageNorItsStack [
	"Named by its nearest class in Pharo's packages or MCP's: here one of a package of neither."

	| snapshot |
	backend
		recordToolCallFinish: self startToolCall
		result: self errorToolResult
		error: (JRPCInvalidParameters new messageText: 'secret').
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'pharo.mcp.exception.type' in: snapshot) equals: 'Error'.
	self assertEmpty: snapshot events.
	snapshot attributes values do: [ :each | self deny: (each isString and: [ each includesSubstring: 'secret' ]) ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAnExceptionOfPharoOrMCPIsNamedByItsOwnClass [
	"Including the notices a compilation raises, which explain a failed evaluation."

	| classes |
	classes := OrderedCollection withAll: {
			           ZeroDivide.
			           KeyNotFound.
			           MCPCommandError.
			           MCPInvalidToolInput }.
	#( #OCUndeclaredVariableNotice #OCUndeclaredVariableWarning #OCSemanticWarning ) do: [ :each |
		self class environment at: each ifPresent: [ :class | classes add: class ] ].
	classes do: [ :each | self assert: (backend reportableClassNameOf: each) equals: each name asString ].
	self assert: (backend reportableClassNameOf: JRPCInvalidParameters) equals: 'Error'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAnExceptionOfWhatPharoLoadsInAStageOfItsOwnIsNamedByItsClass [
	"Iceberg, Tonel and Zinc come into Pharo through baselines BaselineOfPharo does not name, or names under another name, and are Pharo's all the same."

	#( #IceError #IceNothingToCommit #TonelParseError #ZnHttpUnsuccessful ) do: [ :each |
		self class environment
			at: each
			ifPresent: [ :class | self assert: (backend reportableClassNameOf: class) equals: each asString ] ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAnImageCanMakeEveryServerRecordThroughOpenTelemetry [
	"As the image makes its own servers, outside a test."

	| mcp |
	MCP observabilityBackendClass: MCPOpenTelemetryObservabilityBackend.
	DefaultExecutionEnvironment beActiveDuring: [ mcp := MCP new ].
	self assert: mcp observability class equals: MCPOpenTelemetryObservabilityBackend.
	self assert: mcp observability serverInfo isNotNil.
	MCP observabilityBackendClass: nil.
	DefaultExecutionEnvironment beActiveDuring: [ mcp := MCP new ].
	self assert: mcp observability class equals: MCPLocalObservabilityBackend
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testArgumentNamesTheToolDoesNotDeclareAreReportedAsUnknown [
	"Only there: what an agent writes in a name it makes up reaches a single attribute."

	| tool snapshot |
	tool := MCPToolRegistry default toolNamed: 'class_get' ifAbsent: [ self skip: 'class_get is not registered' ].
	backend
		recordToolCallFinish: (backend
				 recordToolCallStart: 'class_get'
				 input: {
						 ('name' -> 'Object').
						 ('colour' -> 'red') } asDictionary
				 dispatchPath: 'direct'
				 context: { (#tool -> tool) } asDictionary)
		result: self successToolResult
		error: nil.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'pharo.mcp.argument.names' in: snapshot) equals: #( 'name' ).
	self assert: (self attributeNamed: 'pharo.mcp.argument.unknown_names' in: snapshot) equals: #( 'colour' )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testAtMostMaxArgumentNamesAreReported [

	| input |
	input := ((1 to: 40) collect: [ :each | 'a' , each printString -> each ]) asDictionary.
	self assertEmpty: (backend argumentNamesIn: input for: nil).
	self assert: (backend unknownArgumentNamesIn: input for: nil) size equals: backend maxArgumentNames
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testConfiguringABackendReconfiguresEveryOtherOne [
	"The providers belong to the whole image: configuring one server's backend configures every other one too, which keeps recording through the providers while the settings are those they were made from, and through new ones when they changed."

	| other |
	other := MCPOpenTelemetryObservabilityBackend new.
	other configureFor: (self serverInfoAt: '9.8.7') settings: (self settingsAskingForTraces: true).
	self assert: other isRecordingTraces.
	self deny: OTTracerProvider current identicalTo: tracerProvider.
	tracerProvider := OTTracerProvider current.
	backend configureFor: (self serverInfoAt: '9.8.7') settings: (self settingsAskingForTraces: true).
	self assert: other isRecordingTraces.
	self assert: other serverInfo version equals: '9.8.7'.
	self assert: OTTracerProvider current identicalTo: tracerProvider.
	backend configureFor: (self serverInfoAt: '9.8.7') settings: ((self settingsAskingForTraces: true)
			 environment: { ('OTEL_EXPORTER_OTLP_ENDPOINT' -> 'http://127.0.0.1:10') } asDictionary;
			 yourself).
	self assert: other isRecordingTraces.
	self deny: OTTracerProvider current identicalTo: tracerProvider
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testConfiguringTakesFromTheSettingsWhetherToRecordContent [

	| asking |
	asking := (MCPOpenTelemetrySettings environment:
			           (Dictionary newFrom: { ('OTEL_INSTRUMENTATION_GENAI_CAPTURE_CONTENT' -> 'SPAN_ONLY') }))
		          home: nil;
		          yourself.
	MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: asking.
	self assert: backend capturesContent.
	MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: (self settingsAskingForTraces: false).
	self deny: backend capturesContent
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testContentAskedForCarriesTheArgumentsAndTheAnswerOfACallThatSucceeded [
	"Each is the object it is, as the conventions ask, not its JSON text. The answer is its structured content when it has some, else its content, and none for an answer that reports an error."

	| structured spans |
	backend capturesContent: true.
	structured := MCPStructureCallToolResult content: #(  ) structuredContent: { ('found' -> 2) } asDictionary.
	{
		self successToolResult.
		structured.
		self errorToolResult } do: [ :each | backend recordToolCallFinish: self startToolCall result: each error: nil ].
	spans := exporter snapshots.
	spans do: [ :each |
			self
				assert: (self attributeNamed: 'gen_ai.tool.call.arguments' in: each) asDictionary
				equals: { ('class' -> 'Object') } asDictionary ].
	self
		assert: ((self attributeNamed: 'gen_ai.tool.call.result' in: spans first) collect: [ :each | each asDictionary ])
		equals: { {
				('type' -> 'text').
				('text' -> 'ok') } asDictionary }.
	self
		assert: (self attributeNamed: 'gen_ai.tool.call.result' in: spans second) asDictionary
		equals: { ('found' -> 2) } asDictionary.
	self assert: (self attributeNamed: 'gen_ai.tool.call.result' in: spans last) isNil
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testContentIsExportedAsAnObject [
	"OTLP carries the arguments and the answer as an AnyValue map, which the conventions ask for, rather than as a string holding JSON."

	| attributes |
	backend capturesContent: true.
	backend
		recordToolCallFinish: self startToolCall
		result: (MCPStructureCallToolResult content: #(  ) structuredContent: { ('found' -> 2) } asDictionary)
		error: nil.
	attributes := ((((OTOtlpJsonTraceEncoder new encodeSpans: exporter snapshots) at: 'resourceSpans') first at: 'scopeSpans') first
		               at: 'spans') first at: 'attributes'.
	#( 'gen_ai.tool.call.arguments' 'gen_ai.tool.call.result' ) do: [ :name |
			attributes
				detect: [ :each | (each at: 'key') = name ]
				ifFound: [ :each | self assert: ((each at: 'value') includesKey: 'kvlistValue') ]
				ifNone: [ self fail: name , ' is not exported' ] ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testContentIsLeftOutUnlessTheSettingsAskForIt [

	| snapshot |
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'gen_ai.tool.call.arguments' in: snapshot) isNil.
	self assert: (self attributeNamed: 'gen_ai.tool.call.result' in: snapshot) isNil
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testEachCallSaysWhetherItsToolWasAdvertised [
	"Whether the server that answered lists the tool in tools/list, or the agent had to find it: an agent calls the tools it sees first more often, so their counts are read with this. A name no tool has says nothing."

	| mcp |
	mcp := self mcp.
	mcp unadvertiseTool: 'class_search'.
	{
		('class_get' -> { ('name' -> 'Point') }).
		('class_search' -> { ('query' -> 'Point') }).
		('no_such_tool' -> {  }) } doWithIndex: [ :call :index |
			mcp server messageProcessor handleJSON: (STONJSON toString: {
						 ('jsonrpc' -> '2.0').
						 ('id' -> index).
						 ('method' -> 'tools/call').
						 ('params' -> {
							  ('name' -> call key).
							  ('arguments' -> call value asDictionary) } asDictionary) } asDictionary) ].
	self
		assert: (exporter snapshots collect: [ :each | self attributeNamed: 'pharo.mcp.tool.advertised' in: each ] as: Array)
		equals: { true. false. nil }
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testEachCallSaysWhoseToolItWentTo [
	"mcp for MCP's own tools, other for another package's, unknown for a name no tool has."

	| tool |
	tool := MCPToolRegistry default toolNamed: 'class_get' ifAbsent: [ self skip: 'class_get is not registered' ].
	{
		tool.
		Object new.
		nil } do: [ :each |
			backend
				recordToolCallFinish: (backend
						 recordToolCallStart: 'class_get'
						 input: Dictionary new
						 dispatchPath: 'direct'
						 context: { (#tool -> each) } asDictionary)
				result: self successToolResult
				error: nil ].
	self
		assert: (exporter snapshots collect: [ :each | self attributeNamed: 'pharo.mcp.tool.origin' in: each ]) asArray
		equals: #( 'mcp' 'other' 'unknown' )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testExceptionTypeNamesAreWhatAnyExceptionIsReportedAs [
	"An exception of a package of neither Pharo nor MCP is reported as its nearest class of theirs, which is among them, and its own class is not. So is a compiler notice an answer names, in a Pharo that has them."

	| names |
	names := MCPOpenTelemetryObservabilityBackend exceptionTypeNames.
	self assert: (names includes: (backend reportableClassNameOf: JRPCInvalidParameters)).
	self deny: (names includes: 'JRPCInvalidParameters').
	self assert: (names includes: 'ZeroDivide').
	self assert: (names includes: 'MCPCommandError').
	self deny: (names includes: '_OTHER').
	self assert: names equals: names copy sort.
	#( #OCUndeclaredVariableNotice #RBNotice )
		detect: [ :each | self class environment includesKey: each ]
		ifFound: [ :each | self assert: (names includes: (backend reportableClassNameOf: (self class environment at: each))) ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testFailedToolCallMarksTheSpanAsAnErrorWithoutItsMessage [

	| record snapshot |
	record := self startToolCall.
	backend recordToolCallFinish: record result: self errorToolResult error: nil.
	snapshot := exporter onlySnapshot.
	self assert: snapshot status equals: OTSpan error.
	self assert: snapshot statusDescription isEmptyOrNil.
	self assert: (self attributeNamed: 'error.type' in: snapshot) equals: 'tool_error'.
	self assert: (self attributeNamed: 'pharo.mcp.error.code' in: snapshot) equals: 'repositoryNotFound'.
	self assert: (self attributeNamed: 'pharo.mcp.error.kind' in: snapshot) equals: 'domain'.
	self assert: record eventKinds equals: #( 'error' )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testFailedToolCallRecordsItsErrorTypeOnTheDurationMetric [

	| record |
	record := self startToolCall.
	backend recordToolCallFinish: record result: self errorToolResult error: nil.
	self
		assert: ((self measurementNamed: 'mcp.server.operation.duration') attributes at: 'error.type' ifAbsent: [ nil ])
		equals: 'tool_error'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testOnlyAClientNameAndVersionThatReadAsSuchAreReported [
	"Self-reported, so text that does not read as a product's name or a version is left out."

	| attributesFor |
	attributesFor := [ :name :version |
		                 (backend clientAttributesIn: { (#client -> {
				                   (#name -> name).
				                   (#version -> version) } asDictionary) } asDictionary) asDictionary ].
	self assert: (attributesFor value: 'VS Code' value: '1.95.0-insider+build.7') equals: (Dictionary newFrom: {
				 ('pharo.mcp.client.name' -> 'VS Code').
				 ('pharo.mcp.client.version' -> '1.95.0-insider+build.7') }).
	{
		('Alice Smith <alice@acme.test>' -> 'latest').
		(42 -> 1).
		((String new: 65 withAll: $a) -> '1.0 beta').
		('café' -> '').
		('_private' -> 'v1') } do: [ :each | self assertEmpty: (attributesFor value: each key value: each value) ].
	self assertEmpty: (backend clientAttributesIn: Dictionary new)
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testOnlyMCPsOwnPackagesNameAnException [
	"Pharo's own packages, as its baselines list them, and MCP's: a user's package cannot pass for one of them by sharing its prefix."

	self assert: (backend isReportablePackageName: 'MCP').
	self assert: (backend isReportablePackageName: 'MCP-OpenTelemetry').
	self assert: (backend isReportablePackageName: ZeroDivide package name).
	self assert: (backend isReportablePackageName: KeyNotFound package name).
	#( 'MCP-SomeoneElses' 'MCPAcme' 'Collections-AcmeSecret' 'Kernel-AcmeInternal' ) do: [ :each |
		self deny: (backend isReportablePackageName: each) description: each ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testOnlyTheSignalsTheSettingsAskForAreRecorded [
	"Each signal follows its own settings: a call is measured without a span when only metrics are asked for, has a span without measurements when only traces are, and a server's start is logged only when logs are."

	| logExporter |
	logExporter := MCPOpenTelemetryRecordingLogRecordExporter new.
	loggerProvider addLogRecordProcessor: (OTSimpleLogRecordProcessor new
			 exporter: logExporter;
			 yourself).
	backend configureFor: (self serverInfoAt: '9.8.7') signals: #( #metrics ).
	backend recordSessionStart.
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	self assertEmpty: exporter snapshots.
	self deny: (self measurementNamed: 'mcp.server.operation.duration') isNil.
	measurements := nil.
	backend configureFor: (self serverInfoAt: '9.8.7') signals: #( #traces ).
	backend recordSessionStart.
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	self assert: exporter snapshots size equals: 1.
	self assert: (self measurementNamed: 'mcp.server.operation.duration') isNil.
	self assertEmpty: logExporter eventNames.
	backend configureFor: (self serverInfoAt: '9.8.7') signals: #( #logs ).
	backend recordSessionStart.
	self assert: logExporter eventNames equals: #( 'pharo.mcp.server.start' )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testOutputBeyondTheBudgetIsFlaggedOnTheSpanAndTheRecord [

	| record snapshot |
	backend outputBudgetBytes: 1.
	record := self startToolCall.
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'pharo.mcp.output_budget.exceeded' in: snapshot).
	self assert: record outputBudgetExceeded.
	self assert: record outputBudgetBytes equals: 1.
	self assert: (record outputBudgetExplanation includesSubstring: 'exceeds budget 1 bytes').
	self assert: record eventKinds equals: #( 'output_budget_exceeded' ).
	self assert: (snapshot events anySatisfy: [ :each | each name = 'pharo.mcp.output_budget_exceeded' ])
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testOutputBudgetExplanationNamesTheBudgetOnlyWhenExceeded [

	backend outputBudgetBytes: 100.
	self assertEmpty: (backend outputBudgetExplanationForByteCount: 100).
	self
		assert: (backend outputBudgetExplanationForByteCount: 101)
		equals: 'Output 101 bytes exceeds budget 100 bytes; consider pagination, handles, or summary-first output'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testProvidersMadeLaterDescribeTheServerToo [

	| attributes |
	backend describeServer: (self serverInfoAt: '9.8.7') for: #( #traces ).
	attributes := OTTracerProvider configuredResource attributes.
	self
		assert: (attributes at: 'service.version') equals: '9.8.7';
		deny: (attributes includesKey: 'host.name')
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testReconfiguringHandsNoShutDownProcessorToTheNextProvider [

	| saved |
	saved := OTSimpleSpanProcessor new exporter: exporter.
	OTSpanProcessor current: saved.
	MCPOpenTelemetryObservabilityBackend configureProvidersWith: (self settingsAskingForTraces: true).
	self deny: (OTTracerProvider current spanProcessors includes: saved).
	self deny: OTSpanProcessor currentIfSet identicalTo: saved
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testReplacingTheProvidersWaitsForNoneOfThemToShutDown [
	"A collector that does not answer holds up neither the reconfiguration nor the calls meanwhile: the providers replaced are shut down in the background. The one a running call's span came from is retired in the critical section that tells the call is running, so it is shut down once that call ends, whenever it ends."

	| reader record elapsed |
	self timeLimit: 30 seconds.
	reader := MCPOpenTelemetryHangingMetricReader new.
	meterProvider addMetricReader: reader.
	record := self startToolCall.
	[
		elapsed := Time millisecondsToRun: [
			           MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: (self settingsAskingForTraces: true) ].
		self assert: elapsed < 5000.
		backend recordToolCallFinish: record result: self successToolResult error: nil.
		self assert: exporter snapshots size equals: 1.
		self assertEmpty: ((MCPOpenTelemetryObservabilityBackend classVariableNamed: #RetiredTracerProviders) value ifNil: [ #(  ) ]).
		self assert: (self waitUntil: [ reader wasEntered and: [ tracerProvider isShutdown ] ]) ] ensure: [ reader open ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testSessionLifecycleGoesThroughTheLogRecordBuilderAndFlushes [
	"The session events build a log record and force a flush on all three
	providers, so this fails if any of that surface moves."

	backend recordSessionStart.
	backend recordSessionEnd.
	self assert: exporter snapshots isEmpty description: 'Session events are logs, not spans.'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testSettingsThatAskForNoTracesRecordOnlyLocally [

	| mcp |
	mcp := MCP new.
	backend := mcp useOpenTelemetryObservabilityWith: (self settingsAskingForTraces: false).
	self deny: backend isRecordingTraces.
	backend recordSessionStart.
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	self assertEmpty: exporter snapshots.
	self assert: backend totalCallCount equals: 1.
	self assert: (backend recentCalls collect: [ :each | each toolName ]) asArray equals: #( #method_compile )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testStartingTheImageAgainConfiguresItsBackendsFromTheSettingsItNowHas [

	| other |
	other := MCPOpenTelemetryObservabilityBackend new.
	backend configureFor: (self serverInfoAt: '9.8.7') configured: true.
	MCPOpenTelemetryObservabilityBackend
		reconfigure: {
				backend.
				other }
		with: (self settingsAskingForTraces: false).
	self deny: backend isRecordingTraces.
	self deny: other isRecordingTraces.
	self deny: OTTracerProvider current identicalTo: tracerProvider.
	MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: (self settingsAskingForTraces: true).
	self assert: backend isRecordingTraces
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testStartingTheImageAgainWithoutTracesLeavesProvidersNoBackendMade [
	"The providers are global and may be the user's."

	backend configureFor: (self serverInfoAt: '9.8.7') configured: false.
	MCPOpenTelemetryObservabilityBackend reconfigure: { backend } with: (self settingsAskingForTraces: false).
	self assert: OTTracerProvider current identicalTo: tracerProvider
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testStatusDistinguishesErrorsFromResults [

	self assert: (backend statusForResult: self successToolResult error: nil) equals: 'ok'.
	self assert: (backend statusForResult: self errorToolResult error: nil) equals: 'error'.
	self assert: (backend statusForResult: nil error: nil) equals: 'error'.
	self assert: (backend statusForResult: self successToolResult error: Error new) equals: 'error'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testStoppingWithoutTracesMakesNoProviders [
	"Asking a provider for itself makes one from the environment, with the SDK's default exporter and resource."

	backend configureFor: (self serverInfoAt: '9.8.7') configured: false.
	OTTracerProvider current: nil.
	OTMeterProvider current: nil.
	OTLoggerProvider current: nil.
	backend recordSessionStart.
	backend shutdown.
	{
		OTTracerProvider.
		OTMeterProvider.
		OTLoggerProvider } do: [ :each | self assert: (each classVariableNamed: #Current) value isNil ]
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheClientIsTheOneItsRequestNamesElseTheLastToInitialize [
	"A modern request says who sends it in its _meta; a legacy client says so only when it initializes, and this server keeps no session."

	| mcp spans |
	mcp := self mcp.
	mcp onInitialize: '2025-06-18' clientInfo: {
			('name' -> ' opencode ').
			('version' -> '1.2.3') } asDictionary.
	mcp rpcToolCall: 'class_search' withParams: { ('query' -> 'Point') } asDictionary.
	MCPRequestMeta
		value: {
				(MCP modernProtocolVersionKey -> '2026-07-28').
				(MCP modernClientInfoKey -> {
					 ('name' -> 'Claude Code').
					 ('version' -> '2.1.0') } asDictionary) } asDictionary
		during: [ mcp rpcToolCall: 'class_search' withParams: { ('query' -> 'Point') } asDictionary ].
	spans := exporter snapshots.
	self assert: spans size equals: 2.
	self assert: (self attributeNamed: 'pharo.mcp.client.name' in: spans first) equals: 'opencode'.
	self assert: (self attributeNamed: 'pharo.mcp.client.version' in: spans first) equals: '1.2.3'.
	self assert: (self attributeNamed: 'pharo.mcp.client.name' in: spans last) equals: 'Claude Code'.
	self assert: (self attributeNamed: 'pharo.mcp.client.version' in: spans last) equals: '2.1.0'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheEnvironmentAddsAttributesButCannotRenameTheServer [
	"The resource the program provides wins over the environment's, as the SDK specification has it."

	| attributes |
	self withEnvironmentVariable: 'OTEL_RESOURCE_ATTRIBUTES' setTo: 'deployment.environment.name=test,service.name=renamed' do: [
			self withEnvironmentVariable: 'OTEL_SERVICE_NAME' setTo: 'renamed-too' do: [
					backend describeServer: (self serverInfoAt: '9.8.7') for: MCPOpenTelemetrySettings signalNames.
					attributes := tracerProvider resource attributes ] ].
	self
		assert: (attributes at: 'deployment.environment.name') equals: 'test';
		assert: (attributes at: 'service.name') equals: 'pharo-mcp'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheExceptionAnErrorAnswerNamesIsReported [
	"A tool that catches what went wrong answers an error naming its class and a code, as evaluate does: no exception escaped, and the answer says which."

	| snapshot |
	backend
		recordToolCallFinish: self startToolCall
		result: (self errorToolResultWith: {
					 (#errorClass -> 'ZeroDivide').
					 (#errorCode -> 'EvaluationRuntimeError') })
		error: nil.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'pharo.mcp.exception.type' in: snapshot) equals: 'ZeroDivide'.
	self assert: (self attributeNamed: 'pharo.mcp.error.code' in: snapshot) equals: 'EvaluationRuntimeError'.
	self assert: (self attributeNamed: 'pharo.mcp.error.kind' in: snapshot) equals: 'domain'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheInstrumentsMeasureAsTheConventionsSay [
	"mcp.server.operation.duration in seconds, with the bucket boundaries the conventions for MCP give it, and the calls over the output budget counted in calls, as UCUM writes a count of things."

	self assert: backend operationDurationHistogram unit equals: 's'.
	self
		assert: backend operationDurationHistogram explicitBucketBoundaries
		equals: (#( 0.01 0.025 0.05 0.1 0.25 0.5 1 2.5 5 10 30 60 120 300 ) collect: [ :each | each asFloat ]).
	self assert: backend outputBudgetExceededCounter unit equals: '{call}'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheOptionsACallChoseAreReported [
	"As the evaluation counts them: an optional property given, an enumerated value other than the default, and the list form of a property that also takes one value."

	| schema input |
	schema := {
		          ('required' -> #( 'name' )).
		          ('properties' -> {
			           ('name' -> { ('type' -> 'string') } asDictionary).
			           ('side' -> {
				            ('type' -> 'string').
				            ('enum' -> #( 'instance' 'class' )).
				            ('default' -> 'instance') } asDictionary).
			           ('packages' -> { ('type' -> #( 'string' 'array' )) } asDictionary).
			           ('limit' -> { ('type' -> 'integer') } asDictionary) } asDictionary) } asDictionary.
	input := {
		         ('name' -> 'Object').
		         ('side' -> 'class').
		         ('packages' -> #( 'A' 'B' )).
		         ('limit' -> 5).
		         ('colour' -> 'red') } asDictionary.
	self
		assert: (backend
				 options: Set new
				 chosenIn: input
				 schema: schema
				 prefix: '') asArray sort
		equals: #( 'limit' 'packages' 'packages[]' 'side=class' )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testThePharoVersionCarriesItsBuild [

	self assert: (MCPOpenTelemetryObservabilityBackend pharoVersion matchesRegex: '\d+\.\d+\.\d+\+build\.\d+')
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheRequestIdIsAStringAndOnlyAnIdIsSent [

	#( 7 'abc' nil ) do: [ :each |
			backend
				recordToolCallFinish: (self startToolCallWith: { (#requestId -> each) } asDictionary)
				result: self successToolResult
				error: nil ].
	self
		assert: (exporter snapshots collect: [ :each | self attributeNamed: 'jsonrpc.request.id' in: each ] as: Array)
		equals: #( '7' 'abc' nil )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheResourceDescribesTheServerAndNothingAboutTheMachine [

	| defaults expected attributes |
	defaults := OTTracerProvider resourceFromDetectors: OTTracerProvider defaultResourceDetectors.
	{
		tracerProvider.
		meterProvider.
		loggerProvider } do: [ :each | each resource: defaults ].
	self
		withEnvironmentVariable: 'OTEL_RESOURCE_ATTRIBUTES'
		setTo: nil
		do: [ backend describeServer: (self serverInfoAt: '9.8.7') for: MCPOpenTelemetrySettings signalNames ].
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	attributes := exporter onlySnapshot resource attributes.
	expected := Set withAll:
		            #( 'service.name' 'service.version' 'telemetry.sdk.name' 'telemetry.sdk.language' 'telemetry.sdk.version'
		               'process.runtime.name' 'process.runtime.version' 'process.runtime.description' ).
	OTTracerProvider defaultOsType ifNotNil: [ expected add: 'os.type' ].
	self
		assert: attributes keys asSet equals: expected;
		assert: (attributes at: 'service.name') equals: 'pharo-mcp';
		assert: (attributes at: 'service.version') equals: '9.8.7';
		assert: (attributes at: 'process.runtime.name') equals: 'pharo';
		assert: meterProvider resource attributes equals: attributes;
		assert: loggerProvider resource attributes equals: attributes
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheScopeIsMCPsWithItsVersion [

	| scope |
	backend recordToolCallFinish: self startToolCall result: self successToolResult error: nil.
	scope := exporter onlySnapshot instrumentationScope.
	self assert: scope name equals: 'mcp-pharo'.
	self assert: scope version equals: MCP version
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheServersOwnSessionEndsAfterThirtyMinutesWithoutACall [

	| start first second third |
	start := DateAndTime
		         year: 2026
		         month: 11
		         day: 22
		         hour: 9
		         minute: 0
		         second: 0.
	first := self sessionOfACallAt: start context: Dictionary new.
	second := self sessionOfACallAt: start + 29 minutes context: Dictionary new.
	third := self sessionOfACallAt: start + 59 minutes context: Dictionary new.
	self assert: second equals: first.
	self deny: third equals: second
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheServersOwnSessionEndsWhenTheClockGoesBack [
	"An image saved and started on another machine, or whose clock was set back, starts a session of its own; a clock set back by less than a minute, as a time synchronization does, keeps it."

	| start first second third |
	start := DateAndTime
		         year: 2026
		         month: 11
		         day: 22
		         hour: 9
		         minute: 0
		         second: 0.
	first := self sessionOfACallAt: start context: Dictionary new.
	second := self sessionOfACallAt: start - 59 seconds context: Dictionary new.
	third := self sessionOfACallAt: start - 2 minutes context: Dictionary new.
	self assert: second equals: first.
	self deny: third equals: second
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheServersOwnSessionEndsWithTheImageSession [
	"A saved image started again, or several copies of it started at once, each start a session of their own, however recent the last call."

	| first |
	first := backend ownSessionId.
	self assert: backend ownSessionId equals: first.
	backend instVarNamed: #ownSessionImageSession put: Object new.
	self deny: backend ownSessionId equals: first
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testTheSessionInTheCallersBaggageIsReported [

	| snapshot |
	backend
		recordToolCallFinish: (self startToolCallWith: { (#meta -> {
					  ('traceparent' -> self remoteTraceparent).
					  ('baggage' -> 'session.id=3f2b8c1e-9d4a-4e7b-8c2d-1a2b3c4d5e6f,other=x') } asDictionary) } asDictionary)
		result: self successToolResult
		error: nil.
	snapshot := exporter onlySnapshot.
	self assert: (self attributeNamed: 'session.id' in: snapshot) equals: '3f2b8c1e-9d4a-4e7b-8c2d-1a2b3c4d5e6f'.
	self assert: (self attributeNamed: 'other' in: snapshot) isNil
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testToolCallExportsASpanDescribingTheCall [

	| tool record snapshot |
	tool := MCPToolRegistry default toolNamed: 'method_compile' ifAbsent: [ self skip: 'method_compile is not registered' ].
	record := backend
		          recordToolCallStart: 'method_compile'
		          input: { (#class -> 'Object') } asDictionary
		          dispatchPath: 'tools/call'
		          context: { (#tool -> tool) } asDictionary.
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	snapshot := exporter onlySnapshot.
	self assert: snapshot name equals: 'tools/call method_compile'.
	self assert: snapshot kind equals: OTSpan server.
	self assert: snapshot status equals: OTSpan unset.
	self assert: (self attributeNamed: 'mcp.method.name' in: snapshot) equals: 'tools/call'.
	self assert: (self attributeNamed: 'gen_ai.tool.name' in: snapshot) equals: 'method_compile'.
	self assert: (self attributeNamed: 'gen_ai.operation.name' in: snapshot) equals: 'execute_tool'.
	self assert: (self attributeNamed: 'pharo.mcp.dispatch_path' in: snapshot) equals: 'tools/call'.
	self assert: (self attributeNamed: 'pharo.mcp.tool.origin' in: snapshot) equals: 'mcp'.
	self assert: (self attributeNamed: 'pharo.mcp.argument.names' in: snapshot) equals: #( 'class' ).
	self assert: (self attributeNamed: 'pharo.mcp.argument.unknown_names' in: snapshot) isNil.
	self deny: (self attributeNamed: 'pharo.mcp.output_budget.exceeded' in: snapshot).
	self assert: (self attributeNamed: 'pharo.mcp.input.bytes' in: snapshot) > 0.
	self assert: (self attributeNamed: 'error.type' in: snapshot) isNil
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testToolCallFailsWhenTheCallItMakesFails [
	"Its own span says only that the call it made failed; that call's span says why."

	| outer inner |
	MCPToolRegistry default toolNamed: 'method_compile' ifAbsent: [ self skip: 'method_compile is not registered' ].
	self mcp rpcToolCall: 'tool_call' withParams: {
			('name' -> 'method_compile').
			('arguments' -> { ('class' -> 'Object') } asDictionary) } asDictionary.
	outer := self spanNamed: 'tools/call tool_call'.
	inner := self spanNamed: 'tools/call method_compile'.
	self assert: outer status equals: OTSpan error.
	self assert: (self attributeNamed: 'error.type' in: outer) equals: 'tool_error'.
	self assert: (self attributeNamed: 'pharo.mcp.error.code' in: outer) equals: 'DispatchedToolFailed'.
	self assert: (self attributeNamed: 'pharo.mcp.error.schema.paths' in: outer) isNil.
	self assert: (self attributeNamed: 'pharo.mcp.exception.type' in: outer) isNil.
	self assert: inner status equals: OTSpan error.
	self assert: (self attributeNamed: 'pharo.mcp.error.kind' in: inner) equals: 'input_schema'.
	self assert: (self attributeNamed: 'pharo.mcp.error.schema.paths' in: inner) equals: #( '/source' ).
	self assert: inner parentSpanContext spanIdHex equals: outer spanContext spanIdHex
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testToolCallIsAChildOfTheTraceContextInTheRequestMeta [

	| snapshot |
	backend
		recordToolCallFinish:
		(self startToolCallWith: { (#meta -> { ('traceparent' -> self remoteTraceparent) } asDictionary) } asDictionary)
		result: self successToolResult
		error: nil.
	snapshot := exporter onlySnapshot.
	self assert: snapshot spanContext traceIdHex equals: '4bf92f3577b34da6a3ce929d0e0e4736'.
	self assert: snapshot parentSpanContext spanIdHex equals: '00f067aa0ba902b7'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testToolCallRecordsCallDurationAndSizeMetrics [

	| record |
	record := self startToolCall.
	backend recordToolCallFinish: record result: self successToolResult error: nil.
	#( 'mcp.server.operation.duration' 'pharo.mcp.tool.input.size' 'pharo.mcp.tool.output.size' ) do: [ :name |
		self deny: (self measurementNamed: name) isNil description: 'The backend should have recorded ' , name ].
	self
		assert: ((self measurementNamed: 'mcp.server.operation.duration') attributes at: 'error.type' ifAbsent: [ nil ]) isNil
		description: 'A successful call must not carry an error type.'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testToolCallWithANameNoToolHasRecordsThatCallToo [
	"As a direct call to that name is recorded: by the caller's name, which the server has no tool for."

	| outer inner |
	self mcp rpcToolCall: 'tool_call' withParams: {
			('name' -> 'no_such_tool').
			('arguments' -> { ('class' -> 'Object') } asDictionary) } asDictionary.
	outer := self spanNamed: 'tools/call tool_call'.
	inner := self spanNamed: 'tools/call no_such_tool'.
	self assert: (self attributeNamed: 'pharo.mcp.tool.origin' in: inner) equals: 'unknown'.
	self assert: (self attributeNamed: 'pharo.mcp.dispatch_path' in: inner) equals: 'via_tool_call'.
	self assert: (self attributeNamed: 'pharo.mcp.error.code' in: inner) equals: 'ToolNotFound'.
	self assert: (self attributeNamed: 'pharo.mcp.argument.unknown_names' in: inner) equals: #( 'class' ).
	self assert: inner parentSpanContext spanIdHex equals: outer spanContext spanIdHex.
	self assert: outer status equals: OTSpan error.
	self assert: (self attributeNamed: 'pharo.mcp.error.code' in: outer) equals: 'DispatchedToolFailed'
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testUsingOpenTelemetryInstallsABackendThatDescribesTheServer [

	| mcp |
	mcp := MCP new.
	backend := mcp useOpenTelemetryObservabilityWith: (self settingsAskingForTraces: true).
	self assert: mcp observability identicalTo: backend.
	self assert: backend class equals: MCPOpenTelemetryObservabilityBackend.
	self assert: mcp observabilityEnabled.
	self assert: (OTTracerProvider current resource attributes at: 'service.version') equals: mcp serverIdentity version
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testUsingOpenTelemetryWithoutTracesLeavesTheProvidersAlone [
	"The providers are global and may be the user's."

	backend := nil.
	Smalltalk garbageCollect.
	MCP new useOpenTelemetryObservabilityWith: (self settingsAskingForTraces: false).
	self assert: OTTracerProvider current identicalTo: tracerProvider
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testWhatAResultFoundIsReported [
	"How many entries a listing matched and whether it showed them all; for MCP's own tools, how a test run ended and which tools a search named. The result is built as MCP's tools build theirs, its facts in the data of its structured content."

	| tool attributes |
	tool := MCPToolRegistry default toolNamed: 'class_get' ifAbsent: [ self skip: 'class_get is not registered' ].
	attributes := (backend
		               resultAttributesFor: (tool successResultText: 'Found.' data: {
					                (#pagination -> {
						                 (#totalCount -> 42).
						                 (#returnedCount -> 20).
						                 (#truncated -> true) } asDictionary).
					                (#runCount -> 3).
					                (#failureCount -> 1).
					                (#errorCount -> 0).
					                (#tools -> {
						                 { (#name -> 'class_get') } asDictionary.
						                 { (#name -> 'not a name') } asDictionary }) } asDictionary)
		               origin: 'mcp') asDictionary.
	self assert: (attributes at: 'pharo.mcp.result.count') equals: 42.
	self assert: (attributes at: 'pharo.mcp.result.more').
	self assert: (attributes at: 'pharo.mcp.test.count') equals: 3.
	self assert: (attributes at: 'pharo.mcp.test.outcome') equals: 'failed'.
	self assert: (attributes at: 'pharo.mcp.tool.refs') equals: #( 'class_get' )
]

{ #category : 'tests' }
MCPOpenTelemetryObservabilityBackendTest >> testWithoutAnEndpointNothingIsSentAndCallsAreStillRecorded [
	"Settings naming no endpoint send nothing, not even to the SDK's default one: no provider is made. The server still records its calls locally."

	| mcp |
	MCPToolRegistry default toolNamed: 'class_search' ifAbsent: [ self skip: 'class_search is not registered' ].
	OTTracerProvider current: nil.
	OTMeterProvider current: nil.
	OTLoggerProvider current: nil.
	mcp := MCP new.
	mcp useOpenTelemetryObservabilityWith: (self settingsAskingForTraces: false).
	mcp rpcToolCall: 'class_search' withParams: { ('query' -> 'Point') } asDictionary.
	self deny: mcp observability isRecordingTraces.
	self assert: mcp observability recentCallRecords size equals: 1.
	self assert: (OTTracerProvider classVariableNamed: #Current) value isNil.
	self assert: OTMeterProvider currentOrNil isNil.
	self assert: OTLoggerProvider currentOrNil isNil.
	self assert: (OTSpanExporter classVariableNamed: #Current) value isNil.
	self assertEmpty: exporter snapshots
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> waitUntil: aBlock [
	"Whether aBlock answers true within ten seconds, giving the processes below this one the processor meanwhile."

	| deadline |
	deadline := Time millisecondClockValue + 10000.
	[ aBlock value ] whileFalse: [
			Time millisecondClockValue > deadline ifTrue: [ ^ false ].
			(Delay forMilliseconds: 10) wait ].
	^ true
]

{ #category : 'private' }
MCPOpenTelemetryObservabilityBackendTest >> withEnvironmentVariable: aName setTo: aStringOrNil do: aBlock [
	"Runs aBlock with the image's environment variable set to aStringOrNil, or unset for nil, and puts it back as it was."

	| environment previous |
	environment := OSEnvironment current.
	previous := environment at: aName ifAbsent: [ nil ].
	aStringOrNil ifNil: [ previous ifNotNil: [ environment removeKey: aName ] ] ifNotNil: [ environment at: aName put: aStringOrNil ].
	^ aBlock ensure: [
			  previous
				  ifNil: [ environment at: aName ifPresent: [ :value | environment removeKey: aName ] ]
				  ifNotNil: [ environment at: aName put: previous ] ]
]
