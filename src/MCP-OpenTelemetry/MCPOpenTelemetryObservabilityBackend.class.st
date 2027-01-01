"
Records an MCP server's calls as its local backend does, and through OpenTelemetry the signals its settings ask for, each by its own variables: MCP's settings file, or else the OTEL_* environment.

This class lives in the optional MCP-OpenTelemetry package so MCP core can remain free of OpenTelemetry dependencies.
"
Class {
	#name : 'MCPOpenTelemetryObservabilityBackend',
	#superclass : 'MCPLocalObservabilityBackend',
	#instVars : [
		'tracer',
		'meter',
		'logger',
		'inputSizeHistogram',
		'outputSizeHistogram',
		'outputBudgetExceededCounter',
		'recordsById',
		'operationDurationHistogram',
		'serverInfo',
		'clock',
		'ownSessionId',
		'ownSessionLastCallAt',
		'sessionMutex',
		'ownSessionImageSession',
		'configuredInSession',
		'capturesContent',
		'signals'
	],
	#classVars : [
		'Backends',
		'OwnPackageNames',
		'PharoPackageNames',
		'ProviderSettings',
		'ProvidersMutex',
		'RetiredTracerProviders',
		'SpansInFlight'
	],
	#category : 'MCP-OpenTelemetry-Observability',
	#package : 'MCP-OpenTelemetry',
	#tag : 'Observability'
}

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> baselineClassNameOf: aProjectSpec [
	"The class of the baseline a project specification names: the one it says, since a project's name need not be its baseline's, or else the one its name gives by convention."

	^ [ aProjectSpec className asString ]
		  on: Error
		  do: [ :error | error return: 'BaselineOf' , aProjectSpec name asString ]
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend class >> configureProvidersWith: aSettings [
	"Rebuilds the image's OpenTelemetry from the settings as they are now, and answers the signals they ask for."

	self resetProviders.
	^ self signalsAskedForBy: aSettings
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> detach: aProviderClass into: dropped [

	[
		aProviderClass currentOrNil ifNotNil: [ :provider |
				aProviderClass current: nil.
				dropped add: provider ] ]
		on: Error
		do: [ :error | error return: nil ]
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> detachProviders [
	"Takes the image's tracer, meter and logger providers, with the span processor and exporter the tracer provider was made from, out of OpenTelemetry's hands without shutting any down, and answers those to shut down now. A provider that cannot be taken out is left for the reset to shut down where it is."

	^ self providersMutex critical: [
			  | dropped |
			  dropped := OrderedCollection new.
			  self detachTracerProviderInto: dropped.
			  {
				  OTMeterProvider.
				  OTLoggerProvider } do: [ :each | self detach: each into: dropped ].
			  dropped ]
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> detachTracerProviderInto: dropped [
	"Takes the tracer provider out, with the span processor and exporter it was made from, into dropped when no call is running that it may have started a span for. Otherwise it is retired, in the critical section that tells which calls are running, and shut down after the last of them ends."

	([ (OTTracerProvider classVariableNamed: #Current) value ]
		 on: Error
		 do: [ :error | error return: nil ]) ifNotNil: [ :provider |
			[
				OTTracerProvider current: nil.
				self spansInFlight
					ifEmpty: [ dropped add: provider ]
					ifNotEmpty: [ :spans | self retiredTracerProviders add: provider -> spans copy ].
				(OTSpanProcessor classVariableNamed: #Current) value: nil.
				(OTSpanExporter classVariableNamed: #Current) value: nil ]
				on: Error
				do: [ :error | error return: nil ] ]
]

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> exceptionTypeNames [
	"Every name pharo.mcp.exception.type can take in this image, sorted: what the class of every exception, and of every compiler notice an answer names as what failed, is reported as."

	| names |
	names := Set new.
	self exceptionTypeRoots do: [ :root | root withAllSubclassesDo: [ :each | names add: (self reportableClassNameOf: each) ] ].
	names remove: '_OTHER' ifAbsent: [ ].
	^ names asArray sort
]

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> exceptionTypeRoots [
	"The classes whose subclasses an exception type is one of: Exception, and the compiler notices, OCNotice from Pharo 13 and RBNotice in Pharo 12."

	^ { Exception }
	  ,
	  (#( #OCNotice #RBNotice )
		   collect: [ :each | self environment at: each ifAbsent: [ nil ] ]
		   thenSelect: [ :each | each isNotNil ])
]

{ #category : 'class initialization' }
MCPOpenTelemetryObservabilityBackend class >> initialize [

	SessionManager default registerToolClassNamed: self name
]

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> isReportablePackageName: aName [
	"Pharo's own packages, which its baselines list, and MCP's: a user's package cannot be taken for one of them by sharing a prefix."

	^ (self pharoPackageNames includes: aName asString) or: [ self ownPackageNames includes: aName asString ]
]

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> ownPackageNames [
	"The packages MCP's baseline lists, read once per image session. None when MCP was loaded without its baseline, so that nothing is taken for MCP's own by mistake."

	^ OwnPackageNames ifNil: [
			  OwnPackageNames := self environment
				                     at: #BaselineOfMCP
				                     ifPresent: [ :baseline |
						                     [ baseline allPackageNames collect: [ :each | each asString ] as: Set ]
							                     on: Error
							                     do: [ Set new ] ]
				                     ifAbsent: [ Set new ] ]
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend class >> ownSessionClockTolerance [
	"How far the clock may go back without ending the server's own session, as a clock synchronization moves it."

	^ 1 minute
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend class >> ownSessionIdleTime [
	"How long the server's own session lasts without a call: the next call after it starts another."

	^ 30 minutes
]

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> packageNamesOfBaselines: baselineNames [
	"The packages these baselines list, with those of the baselines they name as projects, and so on. A baseline the image does not have, or whose specification cannot be read, lists none."

	| names visited pending |
	names := Set new.
	visited := Set new.
	pending := OrderedCollection withAll: baselineNames.
	[ pending isEmpty ] whileFalse: [
			| baselineName |
			baselineName := pending removeFirst asSymbol.
			(visited includes: baselineName) ifFalse: [
					visited add: baselineName.
					self environment at: baselineName ifPresent: [ :baseline |
							[
								| version |
								version := baseline project version.
								names addAll: (version packages collect: [ :each | each name asString ]).
								pending addAll: (version projects collect: [ :each | self baselineClassNameOf: each ]) ]
								on: Error
								do: [ :error | error return: nil ] ] ] ].
	^ names
]

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> pharoBaselineNames [
	"The baselines Pharo is built from: those of its bootstrap, of the stages that load Monticello, Metacello and Iceberg into it, and of the document browser, which its build loads in steps of their own that BaselineOfPharo does not name, and BaselineOfPharo."

	^ #( #BaselineOfPharoBootstrap #BaselineOfMonticello #BaselineOfMetacello #BaselineOfIceberg #BaselineOfPharo #BaselineOfNewToolsDocumentBrowser )
]

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> pharoPackageNames [
	"The packages Pharo is made of, as its own baselines list them, with the projects they load. Read once per image session. A user's package is in none of them whatever its name, so it cannot pass for Pharo's by sharing a prefix."

	^ PharoPackageNames ifNil: [ PharoPackageNames := self packageNamesOfBaselines: self pharoBaselineNames ]
]

{ #category : 'resource' }
MCPOpenTelemetryObservabilityBackend class >> pharoVersion [
	"Pharo's version with its build, as semantic versioning writes build metadata: 14.0.0+build.791. A development image changes from one build to the next."

	| version |
	version := SystemVersion current.
	^ '{1}.{2}.{3}+build.{4}' format: {
			  version major.
			  version minor.
			  version patch.
			  version build }
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> providerClassFor: aSignal [
	"The class whose current provider aSignal, one of MCPOpenTelemetrySettings signalNames, is recorded through."

	^ {
		  (#traces -> OTTracerProvider).
		  (#metrics -> OTMeterProvider).
		  (#logs -> OTLoggerProvider) } asDictionary at: aSignal
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> providersMutex [

	^ ProvidersMutex ifNil: [ ProvidersMutex := Mutex new ]
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend class >> reconfigure: someBackends with: aSettings [
	"Configures each of someBackends afresh from aSettings, the providers once for all of them, which signals they record and whether they record a call's arguments and result. The providers are global and may be the user's: they are rebuilt only when the settings ask for a signal or one of these backends was configured to record through them, and then only when the settings in effect are not those they were made from, so that configuring another server leaves the calls running recording as they started. A call starting its span meanwhile waits for all of it, so that it starts in the providers before or after, never in those being replaced."

	self providersMutex critical: [
			| signals content settings |
			signals := self signalsAskedForBy: aSettings.
			content := [ aSettings capturesContent ]
				           on: Error
				           do: [ :error | error return: false ].
			settings := self settingsInEffectOf: aSettings.
			((signals isNotEmpty or: [ someBackends anySatisfy: [ :each | each isConfiguredToRecord ] ]) and: [
				 ProviderSettings ~= settings ]) ifTrue: [
					self resetProviders.
					ProviderSettings := settings ].
			someBackends do: [ :each |
					each capturesContent: content.
					[ each configureFor: each serverInfo signals: signals ]
						on: Error
						do: [ :error | error return: nil ] ] ]
]

{ #category : 'registry' }
MCPOpenTelemetryObservabilityBackend class >> register: aBackend [

	(Backends ifNil: [ Backends := WeakSet new ]) add: aBackend
]

{ #category : 'registry' }
MCPOpenTelemetryObservabilityBackend class >> registeredBackends [
	"The backends of this kind the image still holds. A weak registry, so that finding them neither walks the heap nor keeps one alive; one dropped since the last garbage collection may still be answered, which costs it a reconfiguration it does not use."

	^ (Backends ifNil: [ ^ #(  ) ]) asArray select: [ :each | each isNotNil ]
]

{ #category : 'reporting' }
MCPOpenTelemetryObservabilityBackend class >> reportableClassNameOf: aClass [
	"The nearest class, from aClass up, that Pharo's own packages or MCP's define, so that no class of the user's leaves the image under its own name."

	| class |
	class := aClass.
	[ class isNotNil ] whileTrue: [
			(self isReportablePackageName: class package name) ifTrue: [ ^ class name asString ].
			class := class superclass ].
	^ '_OTHER'
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend class >> resetProviders [
	"Drops the image's OpenTelemetry providers, processors and exporters, which are global. Those an image was saved with would otherwise keep sending where an earlier session's settings said, after those settings changed or were removed; and a processor a reset shut down would be handed to the next provider. They are shut down in the background, so that a collector that does not answer holds up neither the reconfiguration nor the calls starting meanwhile; the tracer provider only after the last call it may have started a span for has ended, so that the span is still exported."

	| dropped |
	dropped := self providersMutex critical: [
			           | detached |
			           detached := self detachProviders.
			           {
				           OTTracerProvider.
				           OTSpanProcessor.
				           OTSpanExporter.
				           OTMeterProvider.
				           OTLoggerProvider } do: [ :each |
					           [ each reset ]
						           on: Error
						           do: [ :error | error return: nil ] ].
			           detached ].
	dropped do: [ :each | self shutDownInTheBackground: each ]
]

{ #category : 'resource' }
MCPOpenTelemetryObservabilityBackend class >> resourceAttributesFor: aServerInfo [
	"What the image's telemetry says about what ran: this server and its version, the OpenTelemetry SDK, the OS family, and the Pharo and VM versions. Never the host name, the process, its command line or the image's path, which the SDK's default detectors would send and which name the user and the project. An attribute Pharo cannot tell, or the SDK would refuse, is left out, and the others still describe the server."

	| attributes |
	attributes := OrderedDictionary new.
	attributes at: 'service.name' put: 'pharo-mcp'.
	[
		OTTracerProvider defaultResource attributes keysAndValuesDo: [ :key :value |
			(key beginsWith: 'telemetry.sdk.') ifTrue: [ attributes at: key put: value ] ] ]
		on: Error
		do: [ nil ].
	{
		('service.version' -> [ aServerInfo version ]).
		('process.runtime.name' -> [ OTTracerProvider runtimeName ]).
		('process.runtime.version' -> [ self pharoVersion ]).
		('process.runtime.description' -> [ Smalltalk vm version trimBoth ]).
		('os.type' -> [ OTTracerProvider defaultOsType ]) } do: [ :each |
			[ each value value ifNotNil: [ :value | attributes at: each key put: (OTAttributeNormalizer normalizeAttributeValue: value) ] ]
				on: Error
				do: [ nil ] ].
	^ attributes
]

{ #category : 'resource' }
MCPOpenTelemetryObservabilityBackend class >> resourceDetectorsFor: aServerInfo [
	"OTEL_RESOURCE_ATTRIBUTES first, so whoever runs the image can add attributes, such as deployment.environment.name, but not rename the server or change what it says about itself; OTEL_SERVICE_NAME is not read, for the same reason. The server's own attributes are read each time a provider is made, so an image started again elsewhere describes where it runs."

	^ OrderedCollection new
		  add: OTEnvironmentResourceDetector new;
		  add: (OTBlockResourceDetector
				   named: 'mcp'
				   detecting: [
					   OTResource attributes: (self resourceAttributesFor: aServerInfo) schemaUrl: OTTracerProvider semanticConventionsSchemaUrl ]);
		  yourself
]

{ #category : 'resource' }
MCPOpenTelemetryObservabilityBackend class >> resourceIsConfigured [
	"Whether the configuration file the image was started with, named by OTEL_CONFIG_FILE, says what its telemetry describes. Whoever wrote it chose, so it wins."

	^ [ OTConfigurationSource configuredResource isNotNil ]
		  on: Error
		  do: [ false ]
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> retiredTracerProviders [
	"Tracer providers replaced while calls they started spans for were running, each with the spans still to end before it is shut down."

	^ RetiredTracerProviders ifNil: [ RetiredTracerProviders := OrderedCollection new ]
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend class >> scopeName [
	"The instrumentation scope a server's spans, metrics and logs come from."

	^ 'mcp-pharo'
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend class >> scopeVersion [
	"The scope's version: the MCP release this code belongs to."

	^ MCP version
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend class >> settingsInEffectOf: aSettings [
	"The settings the providers would be made from now, or a value equal to no other when they cannot be read."

	^ [ aSettings settingsInEffect ]
		  on: Error
		  do: [ :error | error return: Object new ]
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> shutDownInTheBackground: aProvider [

	[
		[ aProvider shutdown ]
			on: Error
			do: [ :error | error return: nil ] ] forkAt: Processor userBackgroundPriority named: 'MCP OpenTelemetry provider shutdown'
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend class >> signalsAskedForBy: aSettings [
	"The signals aSettings ask to be exported, once MCP's settings file, when it gives any, has replaced the environment's; none when they cannot be read."

	^ [
		  aSettings apply.
		  aSettings signals asArray ]
		  on: Error
		  do: [ :error | error return: #(  ) ]
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> spanEnded: aSpan [
	"Forgets aSpan, and shuts down, in the background so the call is answered meanwhile, each retired tracer provider that no running call has a span of any more."

	| drained |
	drained := self providersMutex critical: [
			           | done |
			           self spansInFlight remove: aSpan ifAbsent: [ nil ].
			           self retiredTracerProviders do: [ :each | each value remove: aSpan ifAbsent: [ nil ] ].
			           done := self retiredTracerProviders select: [ :each | each value isEmpty ].
			           self retiredTracerProviders removeAll: done.
			           done ].
	drained do: [ :each | self shutDownInTheBackground: each key ]
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> spanStarted: aSpan [

	self providersMutex critical: [ self spansInFlight add: aSpan ]
]

{ #category : 'private - providers' }
MCPOpenTelemetryObservabilityBackend class >> spansInFlight [
	"The spans of calls still running, which a tracer provider replaced while they run must outlive."

	^ SpansInFlight ifNil: [ SpansInFlight := IdentitySet new ]
]

{ #category : 'system startup' }
MCPOpenTelemetryObservabilityBackend class >> startUp: resuming [
	"An image starting again may run elsewhere, with other settings or none: every backend of this kind is configured afresh from them, before its server answers a call, and its providers are made again, whatever settings the last session made them from. The calls the last session was running when it saved the image go on in this one, and record nothing when they end; the providers kept for them are shut down. An image without a backend of this kind leaves OpenTelemetry alone."

	| backends retired |
	resuming ifFalse: [ ^ self ].
	OwnPackageNames := nil.
	PharoPackageNames := nil.
	ProviderSettings := nil.
	retired := self providersMutex critical: [
			           | providers |
			           providers := self retiredTracerProviders collect: [ :each | each key ].
			           RetiredTracerProviders := nil.
			           SpansInFlight := nil.
			           providers ].
	retired do: [ :each | self shutDownInTheBackground: each ].
	backends := self registeredBackends.
	backends ifEmpty: [ ^ self ].
	[ self reconfigure: backends with: MCPOpenTelemetrySettings current ]
		on: Error
		do: [ :error | error return: nil ]
]

{ #category : 'private - recording' }
MCPOpenTelemetryObservabilityBackend >> addAttributesFrom: aBlock to: attributes [
	"Adds the attributes aBlock answers, unless it fails: a fact that cannot be read leaves the others, and the span, as they are."

	(self withoutFailingTheCall: aBlock) ifNotNil: [ :more | attributes addAll: more ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> anyValueFor: aJSONValue [
	"aJSONValue as the OpenTelemetry conventions for GenAI ask a call's arguments and result to be recorded: as an AnyValue, the object it is, rather than its JSON text. It is the value its JSON reads as, as a client reads it, so that its keys are strings and its text has the client's line endings. A value OpenTelemetry cannot carry, such as an integer beyond 64 bits, fails, and the attribute is left out."

	^ OTAttributeNormalizer normalizeAttributeValue: (STONJSON fromString: (self jsonStringFor: aJSONValue))
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> argumentAttributesFor: inputObject [
	"The call's arguments as gen_ai.tool.call.arguments, the object they are, only when the settings ask for content."

	(self capturesContent and: [ inputObject isNotNil ]) ifFalse: [ ^ #(  ) ].
	^ { ('gen_ai.tool.call.arguments' -> (self anyValueFor: inputObject)) }
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> argumentNamesIn: inputObject for: aTool [
	"The names of the arguments a call was given that its tool declares, sorted, at most maxArgumentNames. A name the caller made up is only among the unknown ones, so that what an agent writes in a name it invents reaches a single attribute."

	| declared names |
	declared := self declaredArgumentNamesOf: aTool.
	names := (self reportableArgumentNamesIn: inputObject) select: [ :each | declared includes: each ].
	^ names first: (names size min: self maxArgumentNames)
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> beginCall: aRecord named: aToolName input: inputObject context: contextDictionary [
	"Keeps what the call's end needs: its span, when the settings ask for traces; the name the server gives its tool; whose tool it is; the tool, for what its schema declares; and what its measurements carry, unless the call answers no request of its own: a call another dispatched, as the request that did is measured already, or one the context says answers none. A span that fails to start leaves the rest kept."

	| name tool origin operation measured span |
	name := self reportableToolName: aToolName in: contextDictionary.
	tool := contextDictionary at: #tool ifAbsent: [ nil ].
	origin := self originOfTool: tool.
	operation := self operationAttributesNamed: name origin: origin context: contextDictionary.
	measured := (contextDictionary at: #parentRecord ifAbsent: [ nil ]) isNil and: [
		            contextDictionary at: #answersRequest ifAbsent: [ true ] ].
	(self isRecording: #traces) ifTrue: [
			span := self withoutFailingTheCall: [
					        self
						        startSpanNamed: name
						        for: aRecord
						        operation: operation
						        input: inputObject
						        context: contextDictionary ] ].
	self critical: [
			recordsById at: aRecord id put: {
					span.
					name.
					origin.
					tool.
					(measured ifTrue: [ operation ]) } ]
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> capturesContent [
	"Whether a call's span carries its arguments and result, as the settings it was last configured from ask."

	^ capturesContent == true
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> capturesContent: aBoolean [

	capturesContent := aBoolean
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> clientAttributesIn: contextDictionary [
	"The client's name and version, as it reports them: self-reported, so only text that reads as a product's name, a letter then letters, digits, spaces, dots, underscores and hyphens, and as a version, a digit then letters, digits, dots, pluses and hyphens, each at most maxClientTextSize once trimmed."

	| info attributes |
	attributes := OrderedCollection new.
	info := self clientInfoIn: contextDictionary.
	info isDictionary ifFalse: [ ^ attributes ].
	(self reportableClientText: (info mcpAt: #name ifAbsent: [ nil ]) startingWith: [ :each | each isLetter ] then: ' ._-')
		ifNotNil: [ :name | attributes add: 'pharo.mcp.client.name' -> name ].
	(self reportableClientText: (info mcpAt: #version ifAbsent: [ nil ]) startingWith: [ :each | each isDigit ] then: '.+-')
		ifNotNil: [ :version | attributes add: 'pharo.mcp.client.version' -> version ].
	^ attributes
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> clientInfoIn: contextDictionary [
	"Who the client says it is: the identity a modern request's _meta carries, else the one the last initialize gave."

	| meta info |
	meta := contextDictionary at: #meta ifAbsent: [ nil ].
	info := meta isDictionary
		        ifTrue: [ meta at: MCP modernClientInfoKey ifAbsent: [ nil ] ]
		        ifFalse: [ nil ].
	info isDictionary ifTrue: [ ^ info ].
	^ contextDictionary at: #client ifAbsent: [ nil ]
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> clock [
	"What answers the time a call is made at: the time of day, unless set."

	^ clock ifNil: [ [ DateAndTime now ] ]
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> clock: aBlock [

	clock := aBlock
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend >> configureFor: aServerInfo configured: aBoolean [
	"Configures it as settings that ask for every signal, or for none, would."

	self configureFor: aServerInfo signals: (aBoolean
			 ifTrue: [ MCPOpenTelemetrySettings signalNames ]
			 ifFalse: [ #(  ) ])
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend >> configureFor: aServerInfo settings: aSettings [
	"Configures this backend from aSettings, and every other backend of its kind the image holds with it: the providers are global, so rebuilding them for one would leave the others recording through providers that were shut down. They are rebuilt only when the settings ask for a signal or one of these backends was configured to record through them, since they may be the user's, and only when the settings are not those they were made from."

	serverInfo := aServerInfo.
	self class reconfigure: ((self class registeredBackends reject: [ :each | each == self ]) copyWith: self) with: aSettings
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend >> configureFor: aServerInfo signals: someSignals [
	"Records through OpenTelemetry from now on, in this image session, through the providers as they now are, the signals of someSignals, those the settings ask for, once the providers of those signals could be made to describe the server; else none. Instruments made from earlier providers are dropped."

	serverInfo := aServerInfo.
	tracer := nil.
	meter := nil.
	logger := nil.
	inputSizeHistogram := nil.
	outputSizeHistogram := nil.
	outputBudgetExceededCounter := nil.
	operationDurationHistogram := nil.
	configuredInSession := Smalltalk session.
	signals := (someSignals isNotEmpty and: [ self describeServer: aServerInfo for: someSignals ])
		           ifTrue: [ someSignals asArray ]
		           ifFalse: [ #(  ) ]
]

{ #category : 'configuring' }
MCPOpenTelemetryObservabilityBackend >> configureForServer: anMCP [
	"Configures this backend from MCP's settings as they are now: its settings file, or else the OTEL_* environment."

	self
		configureFor: ([ anMCP serverDescription ]
				 on: Error
				 do: [ nil ])
		settings: MCPOpenTelemetrySettings current
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> declaredArgumentNamesOf: aTool [
	"The argument names aTool's input schema declares; none without a tool, or with a schema that cannot be read."

	aTool ifNil: [ ^ Set new ].
	^ [ aTool inputSchema properties collect: [ :each | each name asString ] as: Set ]
		  on: Error
		  do: [ :error | error return: Set new ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> declaredPartOf: aPath in: aSchema [
	"The start of aPath that names only what aSchema declares: the properties it lists, and positions in the lists it describes. A violation about a property the schema does not declare is so placed at the object that holds it, and a name the caller chose never becomes a path."

	| schema declared |
	(self isList: aPath) ifFalse: [ ^ aPath ].
	schema := aSchema.
	declared := OrderedCollection new.
	aPath do: [ :each |
			schema := self schemaAt: each in: schema.
			schema ifNil: [ ^ declared asArray ].
			declared add: each ].
	^ declared asArray
]

{ #category : 'resource' }
MCPOpenTelemetryObservabilityBackend >> describeServer: aServerInfo for: someSignals [
	"Makes the image's OpenTelemetry providers of someSignals, and every provider made from now on, describe this server and nothing that identifies the machine, its user or the image, unless a configuration file says what they describe. Answers whether they do. A provider the SDK would not let describe the server would describe the machine through its default detectors instead, so then nothing is recorded. The provider of a signal not asked for is not made, so that it sends nothing."

	| detectors resource |
	self class resourceIsConfigured ifTrue: [ ^ true ].
	^ [
		  detectors := self class resourceDetectorsFor: aServerInfo.
		  resource := OTTracerProvider resourceFromDetectors: detectors.
		  OTTracerProvider resourceDetectors: detectors.
		  someSignals do: [ :each | (self class providerClassFor: each) current resource: resource ].
		  true ]
		  on: Error
		  do: [ false ]
]

{ #category : 'private - logging' }
MCPOpenTelemetryObservabilityBackend >> emitEventNamed: eventName body: bodyString [

	self logger logRecordBuilder
		eventName: eventName;
		body: bodyString;
		emit
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> endSpan: span withAttributes: attributes failedWith: aStringOrNil record: aRecord at: finishedAt [
	"Instrumentation leaves the status unset for a call that succeeded, and for one refused with a code that says the caller sent a request the server could not serve: aStringOrNil is nil for both. Any other failure is marked with aStringOrNil as its description, which the conventions make the JSON-RPC error's message. The span ends whatever fails before: one never ended is never exported, as if the image had never received the call."

	span ifNil: [ ^ nil ].
	[
		attributes do: [ :each | self withoutFailingTheCall: [ span attributeAt: each key put: each value ] ].
		self withoutFailingTheCall: [
			aRecord outputBudgetExceeded ifTrue: [ span addEventNamed: 'pharo.mcp.output_budget_exceeded' attributes: #(  ) ] ].
		self withoutFailingTheCall: [ aStringOrNil ifNotNil: [ span setStatus: OTSpan error description: aStringOrNil ] ] ] ensure: [
			(self withoutFailingTheCall: [
					 span end: finishedAt.
					 true ]) ifNil: [ self withoutFailingTheCall: [ span end ] ].
			self withoutFailingTheCall: [ self class spanEnded: span ] ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> errorTypeFor: anError result: aToolResult [
	"error.type as the conventions for MCP spell it for a call that failed: the JSON-RPC code of a protocol error, unless that code says the caller sent a request the server could not serve, which is no error of the server's: then nil; tool_error for a call answered with a result that reports an error; and _OTHER, the conventions' fallback, for a call answered with neither, whose process was terminated before it answered. Nothing in the server terminates a call's process: a cancellation is not acted on, and a timeout or a closed connection leaves the call running, so none of their values names what ended it."

	| code |
	(anError isNotNil and: [ anError mcpIsProtocolError ]) ifFalse: [
			^ (anError isNil and: [ aToolResult isNil ])
				  ifTrue: [ '_OTHER' ]
				  ifFalse: [ 'tool_error' ] ].
	code := (self rpcStatusCodeFor: anError) ifNil: [ ^ '_OTHER' ].
	^ (self isServerErrorCode: code)
		  ifTrue: [ code ]
		  ifFalse: [ nil ]
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> finishAttributesFor: aRecord result: aToolResult started: anEntry error: anError errorType: errorType [
	"What is known once a call is answered, with what its start kept in anEntry: its span, its tool's name, whose tool it is and the tool: sizes, what a listing found, the answer itself when the settings ask for content and it is no error, and for a call that did not succeed its error.type when it is the server's error, the code of the JSON-RPC error it was answered with, its kind, its code, the class of the exception it raised or its answer names, and, when the input schema refused it, the keywords and paths it refused. An exception is named by its nearest class in Pharo or MCP, and never by its message or stack. Each fact is read on its own, so one that cannot be read leaves the others."

	| origin tool attributes |
	origin := anEntry at: 3.
	tool := anEntry at: 4 ifAbsent: [ nil ].
	attributes := OrderedCollection new.
	self
		addAttributesFrom: [
				{
					('pharo.mcp.input.bytes' -> aRecord inputByteCount).
					('pharo.mcp.output.bytes' -> aRecord outputByteCount).
					('pharo.mcp.output_budget.exceeded' -> aRecord outputBudgetExceeded) } ]
		to: attributes.
	self addAttributesFrom: [ self resultAttributesFor: aToolResult origin: origin ] to: attributes.
	aRecord status = 'error' ifFalse: [
			self addAttributesFrom: [ self resultContentAttributesFor: aToolResult ] to: attributes.
			^ attributes asArray ].
	errorType ifNotNil: [ attributes add: 'error.type' -> errorType ].
	self
		addAttributesFrom: [ (self rpcStatusCodeFor: anError) ifNil: [ #(  ) ] ifNotNil: [ :code | { ('rpc.status_code' -> code) } ] ]
		to: attributes.
	self
		addAttributesFrom: [ aRecord errorKind ifEmpty: [ #(  ) ] ifNotEmpty: [ :kind | { ('pharo.mcp.error.kind' -> kind) } ] ]
		to: attributes.
	self
		addAttributesFrom: [
				(aRecord errorCode isNotEmpty and: [ self isReportableName: aRecord errorCode ])
					ifTrue: [ { ('pharo.mcp.error.code' -> aRecord errorCode) } ]
					ifFalse: [ #(  ) ] ]
		to: attributes.
	self addAttributesFrom: [ self schemaAttributesFor: aRecord result: aToolResult tool: tool ] to: attributes.
	self
		addAttributesFrom: [
				(anError ifNil: [ self reportableClassNamed: aRecord errorClass ] ifNotNil: [ self reportableClassNameOf: anError class ])
					ifNil: [ #(  ) ]
					ifNotNil: [ :name | { ('pharo.mcp.exception.type' -> name) } ] ]
		to: attributes.
	^ attributes asArray
]

{ #category : 'private - flushing' }
MCPOpenTelemetryObservabilityBackend >> flushProvidersOf: someSignals within: milliseconds [
	"The flush goes on in the background past the wait. An error there is dropped: in a headless image an unhandled one would quit it. The provider of a signal not recorded is not made, so that it sends nothing."

	| done |
	done := Semaphore new.
	[
		[
			someSignals do: [ :each |
					[ (self class providerClassFor: each) current forceFlush ]
						on: Error
						do: [ :error | error return: nil ] ] ] ensure: [ done signal ] ]
		forkAt: Processor userBackgroundPriority
		named: 'MCP OpenTelemetry flush'.
	done waitTimeoutMilliseconds: milliseconds
]

{ #category : 'private - flushing' }
MCPOpenTelemetryObservabilityBackend >> flushTimeoutMilliseconds [

	^ 1000
]

{ #category : 'actions' }
MCPOpenTelemetryObservabilityBackend >> forceFlush [
	"Writes the local metrics, and gives the providers of the signals it records at most flushTimeoutMilliseconds to send what they hold, so that stopping a server never waits on an unreachable collector."

	super forceFlush.
	self recordedSignals ifNotEmpty: [ :recorded | self flushProvidersOf: recorded within: self flushTimeoutMilliseconds ]
]

{ #category : 'initialization' }
MCPOpenTelemetryObservabilityBackend >> initialize [

	super initialize.
	recordsById := Dictionary new.
	sessionMutex := Mutex new.
	self class register: self
]

{ #category : 'private - instruments' }
MCPOpenTelemetryObservabilityBackend >> inputSizeHistogram [

	inputSizeHistogram ifNotNil: [ ^ inputSizeHistogram ].
	inputSizeHistogram := self meter histogramNamed: 'pharo.mcp.tool.input.size' unit: 'By' description: 'MCP tool-call input size'.
	^ inputSizeHistogram
]

{ #category : 'testing' }
MCPOpenTelemetryObservabilityBackend >> isConfiguredToRecord [
	"Whether settings that ask for a signal configured it, so that the providers are its doing."

	^ self signals isNotEmpty
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> isList: anObject [

	^ anObject isCollection and: [ anObject isString not and: [ anObject isDictionary not ] ]
]

{ #category : 'testing' }
MCPOpenTelemetryObservabilityBackend >> isRecording: aSignal [
	"Whether it records aSignal, one of MCPOpenTelemetrySettings signalNames, through the providers as they are."

	^ self recordedSignals includes: aSignal
]

{ #category : 'testing' }
MCPOpenTelemetryObservabilityBackend >> isRecordingTraces [

	^ self isRecording: #traces
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> isReportableId: anObject [
	"An id the caller chose leaves the image only when it reads as one, a UUID or a hexadecimal or alphanumeric token: at most 64 ASCII letters, digits, underscores and hyphens."

	(anObject isString and: [ anObject size between: 1 and: 64 ]) ifFalse: [ ^ false ].
	^ anObject allSatisfy: [ :each | each asInteger < 128 and: [ each isAlphaNumeric or: [ each = $_ or: [ each = $- ] ] ] ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> isReportableName: aString [
	"A name the caller chose leaves the image only when it reads as an identifier, so a value put where a name belongs is never exported: at most 64 ASCII letters, digits, underscores and hyphens, starting with a letter or an underscore."

	| isWordCharacter |
	(aString isString and: [ aString size between: 1 and: 64 ]) ifFalse: [ ^ false ].
	isWordCharacter := [ :each | each asInteger < 128 and: [ each isAlphaNumeric or: [ each = $_ ] ] ].
	^ (aString first isDigit not and: [ isWordCharacter value: aString first ]) and: [
		  aString allSatisfy: [ :each | (isWordCharacter value: each) or: [ each = $- ] ] ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> isReportablePackageName: aName [

	^ self class isReportablePackageName: aName
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> isServerErrorCode: aString [
	"Whether a server's span counts a JSON-RPC error code as its own error. The conventions for MCP count every code but those saying that the caller sent a request the server could not serve: a parse error, an invalid request, an unknown method, invalid params, an unknown tool among them, and a resource not found. A client's span counts them all."

	^ (#( '-32700' '-32600' '-32601' '-32602' '-32002' ) includes: aString) not
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> logger [
	"Made under the providers' critical section, so never from a provider a reconfiguration is replacing."

	logger ifNotNil: [ ^ logger ].
	^ self class providersMutex critical: [
			  logger ifNil: [
					  logger := OTLoggerProvider current
						            loggerNamed: self class scopeName
						            version: self class scopeVersion
						            schemaUrl: ''
						            attributes: #(  ) ] ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> maxArgumentNames [

	^ 32
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> maxClientTextSize [

	^ 64
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> maxSchemaViolations [

	^ 8
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> maxToolRefs [

	^ 16
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> meter [
	"Made under the providers' critical section, so never from a provider a reconfiguration is replacing."

	meter ifNotNil: [ ^ meter ].
	^ self class providersMutex critical: [
			  meter ifNil: [
					  meter := OTMeterProvider current
						           meterNamed: self class scopeName
						           version: self class scopeVersion
						           schemaUrl: ''
						           attributes: #(  ) ] ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> nestedSchemaOf: aProperty [
	"The schema an object-valued property describes, or of the objects in a list."

	| items |
	(aProperty mcpAt: #properties ifAbsent: [ nil ]) ifNotNil: [ ^ aProperty ].
	items := aProperty mcpAt: #items ifAbsent: [ nil ].
	(items isDictionary and: [ (items mcpAt: #properties ifAbsent: [ nil ]) isNotNil ]) ifTrue: [ ^ items ].
	^ nil
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> operationAttributesNamed: aToolName origin: anOrigin context: contextDictionary [
	"What a call's span and its measurements both carry: the operation and its tool, as the OpenTelemetry conventions for MCP name them; the transport, Streamable HTTP, which this server speaks as HTTP/1.1 over TCP; the protocol version the request declares, when it declares one; and whose tool it is."

	| attributes |
	attributes := OrderedCollection new.
	attributes
		add: 'mcp.method.name' -> 'tools/call';
		add: 'gen_ai.tool.name' -> aToolName;
		add: 'gen_ai.operation.name' -> 'execute_tool';
		add: 'network.transport' -> 'tcp';
		add: 'network.protocol.name' -> 'http';
		add: 'network.protocol.version' -> '1.1';
		add: 'pharo.mcp.tool.origin' -> anOrigin.
	self
		addAttributesFrom: [
		(self protocolVersionIn: contextDictionary) ifNil: [ #(  ) ] ifNotNil: [ :version | { ('mcp.protocol.version' -> version) } ] ]
		to: attributes.
	^ attributes asArray
]

{ #category : 'private - instruments' }
MCPOpenTelemetryObservabilityBackend >> operationDurationBucketBoundaries [
	"The bucket boundaries, in seconds, the OpenTelemetry conventions for MCP give mcp.server.operation.duration."

	^ #( 0.01 0.025 0.05 0.1 0.25 0.5 1 2.5 5 10 30 60 120 300 )
]

{ #category : 'private - instruments' }
MCPOpenTelemetryObservabilityBackend >> operationDurationHistogram [
	"In seconds, with the bucket boundaries the conventions for MCP give it."

	operationDurationHistogram ifNotNil: [ ^ operationDurationHistogram ].
	operationDurationHistogram := self meter
		                              histogramNamed: 'mcp.server.operation.duration'
		                              unit: 's'
		                              description: 'MCP request duration as observed on the receiver'
		                              advice: { ('ExplicitBucketBoundaries' -> self operationDurationBucketBoundaries) } asDictionary.
	^ operationDurationHistogram
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> options: aSet chosenBy: aValue at: aPath property: aProperty required: isRequired [

	| nested default enum types |
	nested := self nestedSchemaOf: aProperty.
	nested ifNotNil: [
			((self isList: aValue)
				 ifTrue: [ aValue ]
				 ifFalse: [ { aValue } ]) do: [ :each |
					self
						options: aSet
						chosenIn: each
						schema: nested
						prefix: aPath ].
			^ aSet ].
	default := aProperty mcpAt: #default ifAbsent: [ Object new ].
	aValue = default ifTrue: [ ^ aSet ].
	enum := aProperty mcpAt: #enum ifAbsent: [ nil ].
	enum ifNotNil: [
			(enum includes: aValue) ifTrue: [ aSet add: aPath , '=' , aValue asString ].
			^ aSet ].
	isRequired ifFalse: [ aSet add: aPath ].
	types := aProperty mcpAt: #type ifAbsent: [ #(  ) ].
	types isString ifTrue: [ types := { types } ].
	((types includes: 'array') and: [ types size > 1 and: [ (self isList: aValue) and: [ aValue size > 1 ] ] ]) ifTrue: [
		aSet add: aPath , '[]' ].
	^ aSet
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> options: aSet chosenIn: arguments schema: aSchema prefix: aPrefix [

	| required properties |
	(arguments isDictionary and: [ aSchema isDictionary ]) ifFalse: [ ^ aSet ].
	required := ((aSchema mcpAt: #required ifAbsent: [ #(  ) ]) ifNil: [ #(  ) ]) collect: [ :each | each asString ] as: Set.
	properties := (aSchema mcpAt: #properties ifAbsent: [ nil ]) ifNil: [ Dictionary new ].
	arguments keysAndValuesDo: [ :key :value |
			| name path property |
			name := key asString.
			path := aPrefix ifEmpty: [ name ] ifNotEmpty: [ aPrefix , '.' , name ].
			property := properties mcpAt: name ifAbsent: [ nil ].
			(property isDictionary and: [ value isNotNil ]) ifTrue: [
					self
						options: aSet
						chosenBy: value
						at: path
						property: property
						required: (required includes: name) ] ].
	^ aSet
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> optionsChosenIn: inputObject for: aTool [
	"The options a call chose among those its tool's schema offers: an optional property it gave, an enumerated value other than the default (side=class), and the list form of a property that also takes a single value (packages[]). Sorted, at most maxArgumentNames."

	| schema options |
	aTool ifNil: [ ^ #(  ) ].
	schema := [ aTool inputSchema asJRPCJSON ]
		          on: Error
		          do: [ :error | ^ #(  ) ].
	options := (self
		            options: Set new
		            chosenIn: inputObject
		            schema: schema
		            prefix: '') asArray sort.
	^ options first: (options size min: self maxArgumentNames)
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> originOfTool: aTool [
	"mcp for a tool one of MCP's own packages defines, other for a tool another package registered, unknown when the server has no tool by the name it was called with."

	aTool ifNil: [ ^ 'unknown' ].
	^ (self class ownPackageNames includes: aTool class package name asString)
		  ifTrue: [ 'mcp' ]
		  ifFalse: [ 'other' ]
]

{ #category : 'private - instruments' }
MCPOpenTelemetryObservabilityBackend >> outputBudgetExceededCounter [

	outputBudgetExceededCounter ifNotNil: [ ^ outputBudgetExceededCounter ].
	outputBudgetExceededCounter := self meter
		                               counterNamed: 'pharo.mcp.tool.output_budget.exceeded'
		                               unit: '{call}'
		                               description: 'MCP tool calls exceeding output budget'.
	^ outputBudgetExceededCounter
]

{ #category : 'private - instruments' }
MCPOpenTelemetryObservabilityBackend >> outputSizeHistogram [

	outputSizeHistogram ifNotNil: [ ^ outputSizeHistogram ].
	outputSizeHistogram := self meter
		                       histogramNamed: 'pharo.mcp.tool.output.size'
		                       unit: 'By'
		                       description: 'MCP tool-call output size'.
	^ outputSizeHistogram
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> ownSessionId [
	"The server's own session, for a call whose caller names none: a random id, made as OpenTelemetry makes a trace id, at the first such call, and made again when ownSessionIdleTime has passed since the last one, when the image session changed, so that a saved image started again, or each of its copies, starts a session of its own, or when the clock went back by ownSessionClockTolerance or more; a clock set back less, as a time synchronization does, keeps it. Pharo's UUIDs are not used: they hold the time they were made and an identifier derived from the machine."

	^ self sessionMutex critical: [
			  | now idle imageSession |
			  now := self clock value.
			  imageSession := Smalltalk session.
			  idle := ownSessionLastCallAt ifNotNil: [ now - ownSessionLastCallAt ].
			  (idle isNil or: [
					   ownSessionImageSession ~~ imageSession or: [
						   idle >= self class ownSessionIdleTime or: [ idle negated >= self class ownSessionClockTolerance ] ] ]) ifTrue: [
				  ownSessionId := OTIdGenerator default generateTraceIdHex ].
			  ownSessionImageSession := imageSession.
			  ownSessionLastCallAt := now.
			  ownSessionId ]
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> parentContextIn: contextDictionary [
	"The context a call's span continues: the caller's trace context, which travels in the request's _meta under the unprefixed W3C keys (SEP-414), or the current context when the request carries none, with the span of the call that dispatched this one as parent when one did. A malformed one is ignored rather than allowed to fail the call."

	| meta context |
	meta := contextDictionary at: #meta ifAbsent: [ nil ].
	context := (meta isDictionary and: [ meta isNotEmpty ])
		           ifTrue: [
				           [ OpenTelemetry textMapPropagator extract: OpenTelemetry currentContext from: meta ]
					           on: Error
					           do: [ :error | OpenTelemetry currentContext ] ]
		           ifFalse: [ OpenTelemetry currentContext ].
	^ (self spanOfRecord: (contextDictionary at: #parentRecord ifAbsent: [ nil ]))
		  ifNil: [ context ]
		  ifNotNil: [ :span | context withSpan: span ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> pathOfViolation: aViolation [
	"The path a violation names; for a missing required property, the validator names the object and the property apart, and the path is the property's."

	| path missing |
	aViolation isDictionary ifFalse: [ ^ nil ].
	path := aViolation mcpAt: #path ifAbsent: [ nil ].
	(self isList: path) ifFalse: [ ^ path ].
	(aViolation mcpAt: #keyword ifAbsent: [ nil ]) asString = 'required' ifFalse: [ ^ path ].
	missing := aViolation mcpAt: #expected ifAbsent: [ nil ].
	^ missing isString
		  ifTrue: [ path asArray copyWith: missing ]
		  ifFalse: [ path ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> pointerFor: aPath [

	(self isList: aPath) ifFalse: [ ^ nil ].
	(aPath allSatisfy: [ :each | (each isInteger and: [ each >= 0 ]) or: [ self isReportableName: each ] ]) ifFalse: [ ^ nil ].
	^ String streamContents: [ :stream |
			  aPath do: [ :each |
					  stream
						  nextPut: $/;
						  nextPutAll: each asString ] ]
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> protocolVersionIn: contextDictionary [
	"The protocol version the request declares: in its _meta, as a modern request does, else in its MCP-Protocol-Version header, which a client sends on every request after initialize from the 2025-06-18 revision on. A client of an earlier revision declares it only at initialize, which this call does not see. A request declaring a version the server does not support is refused, so either names one of the server's."

	| meta |
	meta := contextDictionary at: #meta ifAbsent: [ nil ].
	meta isDictionary ifTrue: [ meta at: MCP modernProtocolVersionKey ifPresent: [ :version | ^ version ] ].
	^ contextDictionary at: #protocolVersion ifAbsent: [ nil ]
]

{ #category : 'private - metrics' }
MCPOpenTelemetryObservabilityBackend >> recordMetricsFor: aRecord attributes: someAttributes errorType: errorType rpcStatusCode: aCode [
	"The call's duration and sizes, with the attributes its span carries too and those the conventions for MCP give the server's duration: error.type for the server's error, and the code of the JSON-RPC error it was answered with."

	| attributes |
	attributes := OrderedCollection withAll: someAttributes.
	errorType ifNotNil: [ attributes add: 'error.type' -> errorType ].
	aCode ifNotNil: [ attributes add: 'rpc.status_code' -> aCode ].
	attributes := attributes asArray.
	self operationDurationHistogram record: aRecord durationMilliseconds / 1000.0 attributes: attributes.
	self inputSizeHistogram record: aRecord inputByteCount attributes: attributes.
	self outputSizeHistogram record: aRecord outputByteCount attributes: attributes.
	aRecord outputBudgetExceeded ifTrue: [ self outputBudgetExceededCounter add: 1 attributes: attributes ]
]

{ #category : 'recording' }
MCPOpenTelemetryObservabilityBackend >> recordSessionEnd [
	"Emits pharo.mcp.server.stop when the settings ask for logs, unless the server started before the image last started: a save carried it into this start, and it stops silently, as a call ends."

	((self isRecording: #logs) and: [ self sessionStartedInAnEarlierImageSession not ]) ifTrue: [
		self withoutFailingTheCall: [ self emitEventNamed: 'pharo.mcp.server.stop' body: 'MCP server stopped' ] ].
	super recordSessionEnd
]

{ #category : 'recording' }
MCPOpenTelemetryObservabilityBackend >> recordSessionStart [
	"Emits pharo.mcp.server.start when the settings ask for logs: the server started, not an MCP session, which the server does not keep."

	super recordSessionStart.
	(self isRecording: #logs) ifTrue: [
		self withoutFailingTheCall: [ self emitEventNamed: 'pharo.mcp.server.start' body: 'MCP server started' ] ]
]

{ #category : 'recording' }
MCPOpenTelemetryObservabilityBackend >> recordToolCallFinish: aRecord result: aToolResult error: anError [
	"Records the end of the call locally, and through OpenTelemetry what the settings ask for: its measurements, unless a call dispatched it, and the end of its span, when one was started. What the settings stopped asking for while the call ran is not recorded: no instrument is made to measure the call, and its span is dropped, never ended, so never sent, since either would go where the settings no longer say. Neither is recorded for a call that started before the image last started, which a save carried into this start, whatever the settings now: the session that started it is the one it belongs to, and the time it took is the time the image was not running. A call refused with a code that says the caller sent a request the server could not serve did not succeed, and is no error of the server's: it has no error.type and its span's status stays unset. Each step is guarded on its own, and the span ends whatever fails before it."

	| entry span errorType rpcStatusCode attributes |
	self withoutFailingTheCall: [ super recordToolCallFinish: aRecord result: aToolResult error: anError ].
	aRecord ifNil: [ ^ nil ].
	entry := self critical: [ recordsById removeKey: aRecord id ifAbsent: [ nil ] ].
	entry ifNil: [ ^ aRecord ].
	span := entry first.
	aRecord startedInAnEarlierImageSession ifTrue: [
			span ifNotNil: [ self withoutFailingTheCall: [ self class spanEnded: span ] ].
			^ aRecord ].
	errorType := self withoutFailingTheCall: [
			             aRecord status = 'error'
				             ifTrue: [ self errorTypeFor: anError result: aToolResult ]
				             ifFalse: [ nil ] ].
	rpcStatusCode := self withoutFailingTheCall: [ self rpcStatusCodeFor: anError ].
	((self isRecording: #metrics) and: [ (entry at: 5 ifAbsent: [ nil ]) isNotNil ]) ifTrue: [
			self withoutFailingTheCall: [
					self
						recordMetricsFor: aRecord
						attributes: (entry at: 5)
						errorType: errorType
						rpcStatusCode: rpcStatusCode ] ].
	span ifNil: [ ^ aRecord ].
	self isRecordingTraces ifFalse: [
			self withoutFailingTheCall: [ self class spanEnded: span ].
			^ aRecord ].
	attributes := (self withoutFailingTheCall: [
			               self
				               finishAttributesFor: aRecord
				               result: aToolResult
				               started: entry
				               error: anError
				               errorType: errorType ]) ifNil: [ #(  ) ].
	self
		endSpan: span
		withAttributes: attributes
		failedWith: (errorType ifNotNil: [ (self withoutFailingTheCall: [ self statusDescriptionFor: anError ]) ifNil: [ '' ] ])
		record: aRecord
		at: aRecord finishedAt.
	^ aRecord
]

{ #category : 'recording' }
MCPOpenTelemetryObservabilityBackend >> recordToolCallStart: aToolName input: inputObject dispatchPath: dispatchPath context: contextDictionary [
	"Records the call locally, and begins recording it through OpenTelemetry when the settings ask for traces or metrics."

	| record |
	record := super
		          recordToolCallStart: aToolName
		          input: inputObject
		          dispatchPath: dispatchPath
		          context: contextDictionary.
	(record isNil or: [ (self isRecording: #traces) not and: [ (self isRecording: #metrics) not ] ]) ifTrue: [ ^ record ].
	self withoutFailingTheCall: [
			self
				beginCall: record
				named: aToolName
				input: inputObject
				context: contextDictionary ].
	^ record
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> recordedSignals [
	"The signals it records through the providers as they are: those it was configured for, in this image session. A backend nobody configured, or configured in an earlier image session, whose settings this one may not have, until the image's start configures it again, records none. It records locally either way."

	configuredInSession == Smalltalk session ifFalse: [ ^ #(  ) ].
	^ self signals
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> reportableArgumentNamesIn: inputObject [
	"The names of the arguments a call was given that read as identifiers, sorted, without their values."

	inputObject isDictionary ifFalse: [ ^ #(  ) ].
	^ ((inputObject keys collect: [ :each | each asString ] as: Array) select: [ :each | self isReportableName: each ]) sort
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> reportableClassNameOf: aClass [
	"See the class side, which says every name it can answer."

	^ self class reportableClassNameOf: aClass
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> reportableClassNamed: aName [
	"The nearest class of Pharo or MCP to the class a result names, or nil when it names no class of the image. A name the image never interned names no class, and is not interned for asking."

	| symbol |
	(aName isString and: [ aName isNotEmpty ]) ifFalse: [ ^ nil ].
	symbol := Symbol findInterned: aName.
	symbol ifNil: [ ^ nil ].
	^ self class environment
		  at: symbol
		  ifPresent: [ :class |
				  class isClass
					  ifTrue: [ self reportableClassNameOf: class ]
					  ifFalse: [ nil ] ]
		  ifAbsent: [ nil ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> reportableClientText: anObject startingWith: firstBlock then: punctuation [
	"anObject trimmed, when it is text that starts with an ASCII character firstBlock accepts and goes on with ASCII letters, digits and punctuation, at most maxClientTextSize of them; else nil."

	| text |
	anObject isString ifFalse: [ ^ nil ].
	text := anObject trimBoth.
	(text size between: 1 and: self maxClientTextSize) ifFalse: [ ^ nil ].
	(text allSatisfy: [ :each | each asInteger < 128 and: [ each isAlphaNumeric or: [ punctuation includes: each ] ] ]) ifFalse: [
		^ nil ].
	^ (firstBlock value: text first)
		  ifTrue: [ text ]
		  ifFalse: [ nil ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> reportableToolName: aToolName in: contextDictionary [
	"A tool the server has is named as it names itself. A name it does not have is the caller's, and leaves the image only when it reads as an identifier."

	^ ((contextDictionary at: #tool ifAbsent: [ nil ]) isNotNil or: [ self isReportableName: aToolName ])
		  ifTrue: [ aToolName ]
		  ifFalse: [ '_OTHER' ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> requestIdIn: contextDictionary [
	"The id of the JSON-RPC request the call answers, as a string: nil for a request without one, and for a call another dispatched, which answers no request of its own."

	contextDictionary at: #parentRecord ifPresent: [ :record | record ifNotNil: [ ^ nil ] ].
	contextDictionary at: #requestId ifPresent: [ :id |
			id isString ifTrue: [ ^ id ].
			id ifNotNil: [ ^ id printString ] ].
	^ nil
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> resultAttributesFor: aToolResult origin: anOrigin [
	"What a result says it found, read from the data its structured content carries, as MCP's tools share it: how many entries a listing matched and whether it showed them all; for a test run, how many tests ran and how it ended; for a tool search or description, the tools it named."

	| content data attributes |
	attributes := OrderedCollection new.
	content := [ aToolResult structuredContent ]
		           on: Error
		           do: [ :error | ^ attributes ].
	content isDictionary ifFalse: [ ^ attributes ].
	data := content mcpAt: #data ifAbsent: [ nil ].
	data isDictionary ifFalse: [ ^ attributes ].
	(data mcpAt: #pagination ifAbsent: [ nil ]) ifNotNil: [ :pagination |
			pagination isDictionary ifTrue: [
					| total truncated |
					total := pagination mcpAt: #totalCount ifAbsent: [ nil ].
					truncated := pagination mcpAt: #truncated ifAbsent: [ nil ].
					total isInteger ifTrue: [ attributes add: 'pharo.mcp.result.count' -> total ].
					(truncated == true or: [ truncated == false ]) ifTrue: [ attributes add: 'pharo.mcp.result.more' -> truncated ] ] ].
	anOrigin = 'mcp' ifFalse: [ ^ attributes ].
	attributes addAll: (self testAttributesIn: data).
	(self toolNamesIn: data) ifNotEmpty: [ :names | attributes add: 'pharo.mcp.tool.refs' -> names ].
	^ attributes
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> resultContentAttributesFor: aToolResult [
	"The call's answer as gen_ai.tool.call.result: the object its structured content is, or else its content, only when the settings ask for content."

	(self capturesContent and: [ aToolResult isNotNil ]) ifFalse: [ ^ #(  ) ].
	^ { ('gen_ai.tool.call.result' -> (self anyValueFor: (aToolResult structuredContent ifNil: [ aToolResult content ]) asJRPCJSON)) }
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> rpcStatusCodeFor: anError [
	"rpc.status_code as the conventions for MCP spell it: the code of the JSON-RPC error the call was answered with, or nil for a call answered with a result."

	(anError isNotNil and: [ anError mcpIsProtocolError ]) ifFalse: [ ^ nil ].
	^ [ (anError asJRPCResponseWithId: nil) error code printString ]
		  on: Error
		  do: [ :error | error return: nil ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> schemaAt: aSegment in: aSchema [
	"The schema aSchema gives the property or the list position aSegment names, or nil when it declares none."

	| items |
	aSchema isDictionary ifFalse: [ ^ nil ].
	aSegment isInteger ifTrue: [
			items := aSchema mcpAt: #items ifAbsent: [ nil ].
			^ items isDictionary
				  ifTrue: [ items ]
				  ifFalse: [ nil ] ].
	^ ((aSchema mcpAt: #properties ifAbsent: [ nil ]) ifNil: [ ^ nil ]) mcpAt: aSegment asString ifAbsent: [ nil ]
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> schemaAttributesFor: aRecord result: aToolResult tool: aTool [
	"For a call its input schema refused, how many violations, which keywords and where."

	| attributes |
	attributes := OrderedCollection new.
	aRecord schemaViolationCount > 0 ifFalse: [ ^ attributes ].
	attributes add: 'pharo.mcp.error.schema.violation_count' -> aRecord schemaViolationCount.
	(self schemaKeywordsOf: aRecord) ifNotEmpty: [ :keywords | attributes add: 'pharo.mcp.error.schema.keywords' -> keywords ].
	(self schemaPathsIn: aToolResult tool: aTool) ifNotEmpty: [ :paths | attributes add: 'pharo.mcp.error.schema.paths' -> paths ].
	^ attributes
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> schemaKeywordsOf: aRecord [
	"The JSON Schema keywords the input broke, sorted, at most maxSchemaViolations."

	| keywords |
	keywords := ((aRecord schemaViolationKeywords ifNil: [ #(  ) ]) select: [ :each | self isReportableName: each ]) asArray sort.
	^ keywords first: (keywords size min: self maxSchemaViolations)
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> schemaPathsIn: aToolResult tool: aTool [
	"Where in the input the schema refused it, as JSON pointers (/scope/packages/1), sorted, at most maxSchemaViolations. A missing required property is pointed at, not the object that misses it; a property the schema does not declare is not, but the object that holds it is, the arguments themselves being the empty pointer."

	| schema paths |
	schema := [ aTool inputSchema asJRPCJSON ]
		          on: Error
		          do: [ :error | error return: nil ].
	paths := Set new.
	(self violationsFromDetails: (self errorDetailsFromToolResult: aToolResult)) do: [ :each |
		(self pointerFor: (self declaredPartOf: (self pathOfViolation: each) in: schema)) ifNotNil: [ :pointer | paths add: pointer ] ].
	paths := paths asArray sort.
	^ paths first: (paths size min: self maxSchemaViolations)
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> serverInfo [
	"What this backend's server says it is, as it was last configured with."

	^ serverInfo
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> sessionIdFor: aContext [
	"The session a call belongs to: the one its caller's baggage names, else the server's own."

	^ (self sessionIdIn: aContext) ifNil: [ self ownSessionId ]
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> sessionIdIn: aContext [
	"The session.id entry of the caller's W3C baggage, when it reads as an id: the session the call belongs to, as the caller counts sessions."

	| id |
	id := [ (OTBaggage fromContext: aContext) valueAt: 'session.id' ]
		      on: Error
		      do: [ :error | error return: nil ].
	^ (self isReportableId: id)
		  ifTrue: [ id ]
		  ifFalse: [ nil ]
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> sessionMutex [
	"Made in initialize; made here too for a backend that existed before this was loaded."

	^ sessionMutex ifNil: [ sessionMutex := Mutex new ]
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> signals [
	"The signals it records through OpenTelemetry, as the settings it was last configured from ask: none until it is configured, and none when the providers of those signals could not be made to describe its server."

	^ signals ifNil: [ #(  ) ]
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> spanOfRecord: aRecord [
	"The span of a call still running, or nil."

	aRecord ifNil: [ ^ nil ].
	^ self critical: [ recordsById at: aRecord id ifPresent: [ :entry | entry first ] ]
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> startAttributesFor: aRecord input: inputObject context: contextDictionary parent: aContext [
	"The attributes a call's span has from its start beside those its measurements carry too, set before the span starts so a sampler sees them. They follow the OpenTelemetry conventions for MCP where those name the fact, and say nothing the caller passed but the request's id, argument names, those its tool declares apart from the others, the options its tool's schema offers that it chose, the session its trace context names, or else the server's own, the client it says it is, whether the server lists its tool in tools/list, and the arguments themselves when the settings ask for content. Each fact is read on its own, so one that cannot be read leaves the others."

	| attributes tool |
	tool := contextDictionary at: #tool ifAbsent: [ nil ].
	attributes := OrderedCollection new.
	self
		addAttributesFrom: [
		(self requestIdIn: contextDictionary) ifNil: [ #(  ) ] ifNotNil: [ :id | { ('jsonrpc.request.id' -> id) } ] ]
		to: attributes.
	self addAttributesFrom: [ { ('pharo.mcp.dispatch_path' -> aRecord dispatchPath) } ] to: attributes.
	self
		addAttributesFrom: [
			contextDictionary
				at: #advertised
				ifPresent: [ :advertised | { ('pharo.mcp.tool.advertised' -> advertised) } ]
				ifAbsent: [ #(  ) ] ]
		to: attributes.
	self addAttributesFrom: [ { ('session.id' -> (self sessionIdFor: aContext)) } ] to: attributes.
	self addAttributesFrom: [ self clientAttributesIn: contextDictionary ] to: attributes.
	self
		addAttributesFrom: [
				(self argumentNamesIn: inputObject for: tool)
					ifEmpty: [ #(  ) ]
					ifNotEmpty: [ :names | { ('pharo.mcp.argument.names' -> names) } ] ]
		to: attributes.
	self
		addAttributesFrom: [
				(self unknownArgumentNamesIn: inputObject for: tool)
					ifEmpty: [ #(  ) ]
					ifNotEmpty: [ :names | { ('pharo.mcp.argument.unknown_names' -> names) } ] ]
		to: attributes.
	self
		addAttributesFrom: [
				(self optionsChosenIn: inputObject for: tool)
					ifEmpty: [ #(  ) ]
					ifNotEmpty: [ :options | { ('pharo.mcp.argument.options' -> options) } ] ]
		to: attributes.
	self addAttributesFrom: [ self argumentAttributesFor: inputObject ] to: attributes.
	^ attributes asArray
]

{ #category : 'private - spans' }
MCPOpenTelemetryObservabilityBackend >> startSpanNamed: aName for: aRecord operation: operationAttributes input: inputObject context: contextDictionary [
	"Starts the call's span, named as the server names its tool, as a child of the call that dispatched it when one did, else of the caller's trace context. The span is started and known to be running in one critical section, which a reconfiguration takes too, so that the provider it is started in is not shut down before it ends."

	| parent attributes |
	parent := self parentContextIn: contextDictionary.
	attributes := operationAttributes , (self
		               startAttributesFor: aRecord
		               input: inputObject
		               context: contextDictionary
		               parent: parent).
	^ self class providersMutex critical: [
			  | started |
			  started := (self tracer spanBuilderNamed: 'tools/call ' , aName)
				             kind: OTSpan server;
				             inContext: parent;
				             attributes: attributes;
				             startSpan.
			  self class spanStarted: started.
			  started ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> statusDescriptionFor: anError [
	"A failed call's status description: the message of the JSON-RPC error it was answered with, as the conventions for MCP ask, or none for a call answered with a result that reports an error, which is no JSON-RPC error."

	(anError isNotNil and: [ anError mcpIsProtocolError ]) ifFalse: [ ^ '' ].
	^ [ (anError mcpJRPCResponseWithId: nil) error message ifNil: [ '' ] ]
		  on: Error
		  do: [ :error | error return: '' ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> testAttributesIn: aContent [

	| run failures errors |
	run := aContent mcpAt: #runCount ifAbsent: [ nil ].
	run isInteger ifFalse: [ ^ #(  ) ].
	failures := aContent mcpAt: #failureCount ifAbsent: [ 0 ].
	errors := aContent mcpAt: #errorCount ifAbsent: [ 0 ].
	^ {
		  ('pharo.mcp.test.count' -> run).
		  ('pharo.mcp.test.outcome' -> ((errors isInteger and: [ errors > 0 ])
			    ifTrue: [ 'errored' ]
			    ifFalse: [
					    (failures isInteger and: [ failures > 0 ])
						    ifTrue: [ 'failed' ]
						    ifFalse: [
								    run > 0
									    ifTrue: [ 'passed' ]
									    ifFalse: [ 'none' ] ] ])) }
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> toolNamesIn: aContent [
	"The tools a search listed or a description described, at most maxToolRefs."

	| entries names |
	entries := (aContent mcpAt: #tools ifAbsent: [ nil ]) ifNil: [ #(  ) ].
	(self isList: entries) ifFalse: [ entries := #(  ) ].
	(aContent mcpAt: #tool ifAbsent: [ nil ]) ifNotNil: [ :tool | entries := entries asArray copyWith: tool ].
	names := OrderedCollection new.
	entries do: [ :each |
			| name |
			name := each isDictionary
				        ifTrue: [ each mcpAt: #name ifAbsent: [ nil ] ]
				        ifFalse: [ nil ].
			((self isReportableName: name) and: [ (names includes: name asString) not ]) ifTrue: [ names add: name asString ] ].
	^ (names first: (names size min: self maxToolRefs)) asArray
]

{ #category : 'accessing' }
MCPOpenTelemetryObservabilityBackend >> tracer [
	"Made under the providers' critical section, so never from a provider a reconfiguration is replacing."

	tracer ifNotNil: [ ^ tracer ].
	^ self class providersMutex critical: [
			  tracer ifNil: [
					  tracer := OTTracerProvider current
						            tracerNamed: self class scopeName
						            version: self class scopeVersion
						            schemaUrl: ''
						            attributes: #(  ) ] ]
]

{ #category : 'private - reporting' }
MCPOpenTelemetryObservabilityBackend >> unknownArgumentNamesIn: inputObject for: aTool [
	"The argument names a call was given that its tool does not declare, all of them for a tool the server does not have: what agents expect a tool to take. Sorted, at most maxArgumentNames."

	| declared names |
	declared := self declaredArgumentNamesOf: aTool.
	names := (self reportableArgumentNamesIn: inputObject) reject: [ :each | declared includes: each ].
	^ names first: (names size min: self maxArgumentNames)
]

{ #category : 'private - recording' }
MCPOpenTelemetryObservabilityBackend >> withoutFailingTheCall: aBlock [
	"Recording is never a reason for a tool call to fail. A warning while recording, such as a deprecation the SDK runs into, is resumed as a tool call resumes it, and the recording goes on; anything that goes wrong is dropped, and the call goes on unrecorded."

	^ [
		  aBlock
			  on: Warning , UnhandledError
			  do: [ :warning | warning mcpResume ] ]
		  on: Error
		  do: [ :error | error return: nil ]
]
