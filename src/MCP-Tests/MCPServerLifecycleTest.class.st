"
Tests MCP HTTP server lifecycle behavior that must survive image save and restart boundaries.
"
Class {
	#name : 'MCPServerLifecycleTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Server',
	#package : 'MCP-Tests',
	#tag : 'Server'
}

{ #category : 'private' }
MCPServerLifecycleTest >> aFreePort [
	"A port nothing holds, found by holding one for as long as it takes to read its number."

	| socket port |
	socket := ZnNetworkingUtils serverSocketOn: 0.
	port := socket port.
	socket destroy.
	^ port
]

{ #category : 'private' }
MCPServerLifecycleTest >> aServerOnAFreePort [

	^ MCPSocketRecordingTestServer new
		  bindingAddress: #[ 127 0 0 1 ];
		  port: self aFreePort;
		  yourself
]

{ #category : 'private' }
MCPServerLifecycleTest >> processesOf: aServer [

	^ Process allSubInstances select: [ :each | each isTerminated not and: [ each name beginsWith: aServer serverProcessName ] ]
]

{ #category : 'private' }
MCPServerLifecycleTest >> start: aServer andInTheMiddle: aBlock [
	"Start aServer, and run aBlock in another process in the middle of the start. The start waits a moment for aBlock to end, and no longer, since aBlock may wait for the start."

	| other |
	aServer inTheMiddleOfAStart: [
			other := aBlock fork.
			self waitUntil: [ other isTerminated ] forMilliseconds: 200 ].
	aServer start.
	self assert: (self waitUntil: [ other isTerminated ] forMilliseconds: 5000)
]

{ #category : 'private' }
MCPServerLifecycleTest >> stopAndForget: anMCP [
	"A server made by startOnPort: has the observability export a plain MCP has, so what it wrote goes with it."

	| directory |
	anMCP ifNil: [ ^ self ].
	directory := [ anMCP observability exportInstanceDirectory ]
		             on: Error
		             do: [ :error | nil ].
	[ anMCP stop ]
		on: Error
		do: [ :error | error return ].
	directory ifNotNil: [ directory asFileReference exists ifTrue: [ directory asFileReference deleteAll ] ]
]

{ #category : 'private' }
MCPServerLifecycleTest >> stopEveryProcessOf: aServer [
	"A process that the server lost would keep its port."

	aServer stop.
	(self processesOf: aServer) do: [ :each | each terminate ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testADeferredActionRunsAtOnceOutsideAResponse [

	| ran |
	ran := false.
	MCPPostResponseActions value: nil during: [ MCPPostResponseActions defer: [ ran := true ] ].
	self assert: ran
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAPortHeldAtEveryAddressIsNotSharedAtOneOfThem [
	"Two listeners on one port share the calls between them, unnoticed. macOS still allows this pair."

	| occupiedSocket server |
	OSPlatform current isMacOSX ifTrue: [ ^ self skip ].
	occupiedSocket := ZnNetworkingUtils serverSocketOn: 0.
	server := MCPSocketSafeZnServer new.
	[
		server
			bindingAddress: #[ 127 0 0 1 ];
			port: occupiedSocket port.
		self should: [ server initializeServerSocket ] raise: SocketError.
		self deny: server isListening ] ensure: [
			server stop: false.
			occupiedSocket destroy ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAPortHeldAtOneAddressIsNotSharedAtEveryAddress [
	"The other order: the port is held at 127.0.0.1, and a server asks for every address, by naming none or by 0.0.0.0. macOS still allows this pair."

	| holder |
	OSPlatform current isMacOSX ifTrue: [ ^ self skip ].
	holder := self aServerOnAFreePort.
	[
		holder initializeServerSocket.
		{
			nil.
			#[ 0 0 0 0 ] } do: [ :each |
				| server |
				server := MCPSocketSafeZnServer new.
				[
					server
						bindingAddress: each;
						port: holder port.
					self should: [ server initializeServerSocket ] raise: SocketError.
					self deny: server isListening ] ensure: [ server stop: false ] ] ] ensure: [ holder stop: false ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAPortHeldAtOneAddressIsNotSharedThere [
	"The address of an MCP server, held by another process as much as by this image."

	| holder server |
	holder := self aServerOnAFreePort.
	server := MCPSocketSafeZnServer new.
	[
		holder initializeServerSocket.
		server
			bindingAddress: holder bindingAddress;
			port: holder port.
		self should: [ server initializeServerSocket ] raise: SocketError.
		self assert: holder isListening.
		self deny: server isListening ] ensure: [
			server stop: false.
			holder stop: false ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAPortHeldByAnotherServerIsNamedInTheError [
	"The socket error says the address is in use; it does not say that the image itself is using it. Nor will that server let go of the port while this one waits for it, so the start fails at once."

	| holder blocked message milliseconds |
	holder := self mcpWithoutObservabilityExport
		          port: 0;
		          start;
		          yourself.
	blocked := self mcpWithoutObservabilityExport
		           port: holder port;
		           yourself.
	[
		milliseconds := Time millisecondsToRun: [
				                message := [
					                           blocked start.
					                           nil ]
					                           on: Error
					                           do: [ :error | error messageText ] ].
		self assert: message isNotNil description: 'Starting on a held port should fail.'.
		self assert: (message includesSubstring: 'Another MCP in this image is listening on that port').
		self assert: (message includesSubstring: holder port asString).
		self assert: milliseconds < 1000 ] ensure: [
			blocked stop.
			holder stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAProgramStartedFromTheImageLeavesThePortFree [
	"The program runs longer than the server is stopped, as one started from an evaluation does through a save. With the socket of the server it would keep the port, and the server could not listen again."

	| server |
	OSPlatform current isWindows ifTrue: [ ^ self skip ].
	server := self aServerOnAFreePort.
	[
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		LibC uniqueInstance system: 'sleep 3 > /dev/null 2>&1 &'.
		server stop: false.
		server initializeServerSocket.
		self assert: server isListening ] ensure: [ server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testARunningServerTellsTheMachineToReadItsSockets [
	"The virtual machine reads its sockets only when told to, so a running server keeps one process telling it, at the priority calls are served at, above every evaluation. Zinc's restart around a save replaces it, and a stop ends it."

	| first second server |
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: 0.
	[
		server start.
		first := server socketPoller.
		self assert: first priority equals: Processor lowIOPriority.
		self deny: first isTerminated.
		server stop: false.
		self assert: first isTerminated.
		self assert: server socketPoller isNil.
		server start.
		second := server socketPoller.
		self deny: second isTerminated.
		self deny: second identicalTo: first ] ensure: [ server stop ].
	self assert: second isTerminated
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAServerReadsTheSettingsOfTheAccountItRunsUnder [
	"An image saved under one account may start again under another, with another home: a server that was set no settings reads them again each time it takes its configuration."

	| server |
	server := MCP new.
	[
		self deny: server userSettings identicalTo: server userSettings.
		self assert: server userSettings folder equals: MCPUserSettings current folder ] ensure: [ self stopAndForget: server ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAServerTakesItsUsersConfigurationWhenItStarts [
	"Whatever started the image, even with nothing but MCP new, port: 0 and start."

	| directory server |
	directory := FileLocator temp asFileReference / ('mcp-user-configuration-' , UUID new asString).
	(directory / 'pharo-mcp') ensureCreateDirectory.
	directory / 'pharo-mcp' / 'config.json' writeStreamDo: [ :stream |
			stream nextPutAll:
				'{ "tools": { "advertise": ["repository_search"], "unadvertise": ["tool_search"], "remove": ["class_get"] },
			"prompts": { "add": [ { "name": "review", "messages": "Review it." } ] },
			"resources": { "remove": "*" } }' ].
	server := nil.
	[
		server := MCP new.
		server userSettings: (MCPUserSettings withEnvironment: (Dictionary newFrom: { ('XDG_CONFIG_HOME' -> directory fullName) })).
		server port: 0.
		self assert: (server advertisedToolNames includes: 'tool_search').
		self assert: (server toolNames includes: 'class_get').
		server start.
		self assert: (server advertisedToolNames includes: 'repository_search').
		self deny: (server advertisedToolNames includes: 'tool_search').
		self deny: (server toolNames includes: 'class_get').
		self assert: ((server rpcToolsList at: #tools) anySatisfy: [ :each | (each at: #name) = 'repository_search' ]).
		self assert: ((server rpcPromptsList at: #prompts) anySatisfy: [ :each | (each at: #name) = 'review' ]).
		self assertEmpty: (server rpcResourcesList at: #resources) ] ensure: [
			self stopAndForget: server.
			directory ensureDeleteAll ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAStartedServerIsListedEvenWhenNothingHoldsIt [
	"A started server is held by its own process and socket, which is what turns a port held by a forgotten server into something visible."

	| before appeared |
	before := MCP allServers.

	(self mcpWithoutObservabilityExport port: 0) start.

	appeared := MCP allServers reject: [ :each | before identityIncludes: each ].
	[
		self assert: appeared size equals: 1.
		self assert: appeared first isRunning.
		self assert: appeared first isListening ] ensure: [ appeared do: [ :each | each stop ] ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAbruptClientDisconnectReleasesConnection [

	| clientStream server |
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: 0.
	[
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		clientStream := SocketStream openConnectionToHost: #[ 127 0 0 1 ] port: server port.
		self assert: (self waitUntil: [ server connections isNotEmpty ] forMilliseconds: 3000).
		clientStream close.
		clientStream := nil.
		self assert: (self waitUntil: [ server connections isEmpty ] forMilliseconds: 3000) ] ensure: [
			clientStream ifNotNil: [ clientStream close ].
			server stop: false ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAnAnswerOutlivesARestartDuringItsRequest [
	"Zinc restarts the servers it manages around every image save, from the process that asked for the save. A call that saves the image is answered on the connection it came in on, so that connection stays open through the restart."

	| answer server |
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: 0;
		onRequestRespond: [ :request |
				server stop: false.
				server start.
				ZnResponse ok: (ZnEntity text: 'answered') ].
	[
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		answer := ZnClient new
			          beOneShot;
			          timeout: 5;
			          http;
			          host: '127.0.0.1';
			          port: server port;
			          get.
		self assert: answer equals: 'answered'.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000) ] ensure: [ server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAnErrorReleasingTheSocketStillFreesThePort [
	"The listener releases its socket while it handles an error. Another error there would end it, and quit a headless image."

	| server |
	server := MCPSocketRecordingTestServer new.
	[
		server
			bindingAddress: #[ 127 0 0 1 ];
			port: 0;
			failToReleaseWith: KeyNotFound new.
		server initializeServerSocket.
		server handleErrorDuringListen: SocketError new.
		self deny: server isListening.
		self deny: server createdSockets first isValid ] ensure: [
			server
				failToReleaseWith: nil;
				stop: false ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAnImageStartingAgainTakesItsUsersConfigurationAgain [
	"Zinc starts the listeners of a saved image again without their server's start. The user may have changed their configuration since the image was saved."

	| directory file server |
	directory := FileLocator temp asFileReference / ('mcp-user-configuration-' , UUID new asString).
	(directory / 'pharo-mcp') ensureCreateDirectory.
	file := directory / 'pharo-mcp' / 'config.json'.
	server := nil.
	[
		server := MCP new.
		server userSettings: (MCPUserSettings withEnvironment: (Dictionary newFrom: { ('XDG_CONFIG_HOME' -> directory fullName) })).
		server port: 0.
		server start.
		self assert: (server toolNames includes: 'class_get').
		file writeStreamDo: [ :stream | stream nextPutAll: '{ "tools": { "remove": ["class_get"] } }' ].
		MCP adoptUsersConfigurationIn: { server }.
		self deny: (server toolNames includes: 'class_get').
		self deny: (server rpcToolsList at: #tools) isEmpty.
		self deny: ((server rpcToolsList at: #tools) anySatisfy: [ :each | (each at: #name) = 'class_get' ]) ] ensure: [
			self stopAndForget: server.
			directory ensureDeleteAll ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testAnInvalidSocketHasNoDescriptor [

	| socket |
	socket := Socket newTCP.
	socket destroy.
	self should: [ MCPSocketDescriptor of: socket ] raise: SocketError
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testBindFailureDestroysTheSocketItCreated [

	| occupiedSocket server |
	occupiedSocket := ZnNetworkingUtils serverSocketOn: 0.
	server := MCPSocketRecordingTestServer new.
	[
		server port: occupiedSocket port.
		3 timesRepeat: [
				[ server initializeServerSocket ]
					on: SocketError
					do: [ :error | error return ] ].
		self assert: server createdSockets size equals: 3.
		self assert: (server createdSockets allSatisfy: [ :each | each isValid not ]) ] ensure: [
			server stop: false.
			occupiedSocket destroy ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testBindFailureIsRememberedUntilTheServerBinds [

	| occupiedSocket server |
	occupiedSocket := ZnNetworkingUtils serverSocketOn: 0.
	server := MCPSocketSafeZnServer new.
	[
		server port: occupiedSocket port.
		self assert: ([ server listenLoop ]
				 on: SocketError
				 do: [ false ]).
		self assert: server lastListenError isNotNil.
		occupiedSocket destroy.
		occupiedSocket := nil.
		server initializeServerSocket.
		self assert: server lastListenError isNil ] ensure: [
			server stop: false.
			occupiedSocket ifNotNil: [ :socket | socket destroy ] ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testBindSuccessKeepsTheSocketItCreated [

	| server |
	server := MCPSocketRecordingTestServer new.
	[
		server
			bindingAddress: #[ 127 0 0 1 ];
			port: 0.
		server initializeServerSocket.
		self assert: server createdSockets size equals: 1.
		self assert: server createdSockets first isValid.
		self deny: server port isZero ] ensure: [ server stop: false ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testLoadingKeepsTheSocketsOfRunningServersInTheImage [
	"As those of a server that a version which did not mark them started. Loading the class initializes it."

	| closed connected listening server |
	OSPlatform current isWindows ifTrue: [ ^ self skip ].
	server := MCPSocketSafeZnServer new.
	listening := Socket newTCP.
	connected := Socket newTCP.
	closed := Socket newTCP.
	[
		closed destroy.
		server instVarNamed: 'serverSocket' put: listening.
		server connections
			add: (SocketStream on: closed);
			add: (SocketStream on: connected).
		self deny: (MCPSocketDescriptor of: listening) isClosedOnExec.
		self deny: (MCPSocketDescriptor of: connected) isClosedOnExec.
		MCPSocketSafeZnServer initialize.
		self assert: (MCPSocketDescriptor of: listening) isClosedOnExec.
		self assert: (MCPSocketDescriptor of: connected) isClosedOnExec ] ensure: [
			listening destroy.
			connected destroy ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testMultipleServersCanListenOnDifferentPorts [

	| first second |
	first := self mcpWithoutObservabilityExport.
	second := self mcpWithoutObservabilityExport.
	[
		first
			port: 0;
			start.
		second
			port: 0;
			start.
		self assert: first isListening.
		self assert: second isListening.
		self deny: first port equals: second port ] ensure: [
			second stop.
			first stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testRetryDelayDoublesUpToItsMaximum [

	| server |
	server := MCPSocketSafeZnServer new.
	self assert: (server socketRestartDelayAfter: server initialSocketRestartDelayMilliseconds) equals: 500.
	self assert: (server socketRestartDelayAfter: 500) equals: 1000.
	self
		assert: (server socketRestartDelayAfter: server maximumSocketRestartDelayMilliseconds)
		equals: server maximumSocketRestartDelayMilliseconds
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testRunningServersAreTheStartedOnes [

	| server |
	server := self mcpWithoutObservabilityExport
		          port: 0;
		          start;
		          yourself.
	[
		self assert: (MCP runningServers identityIncludes: server).
		server stop.
		self deny: (MCP runningServers identityIncludes: server) ] ensure: [ server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testServersAreListedByPort [

	| created ports |
	created := (1 to: 2) collect: [ :ignored |
			           self mcpWithoutObservabilityExport
				           port: 0;
				           yourself ].
	[
		created do: [ :each | each start ].
		ports := MCP allServers collect: [ :each | each port ] as: Array.
		self assert: ports equals: ports sorted ] ensure: [ created do: [ :each | each stop ] ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testSocketSafeServerHandlesBindFailure [

	| occupiedSocket server |
	occupiedSocket := ZnNetworkingUtils serverSocketOn: 0.
	server := MCPSocketSafeZnServer new.
	[
		server port: occupiedSocket port.
		self assert: ([ server listenLoop ]
				 on: SocketError
				 do: [ false ]).
		self deny: server isListening ] ensure: [
			server stop: false.
			occupiedSocket destroy ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testSocketSafeServerRestartsAfterBindFailure [

	| occupiedSocket port server |
	occupiedSocket := ZnNetworkingUtils serverSocketOn: 0.
	port := occupiedSocket port.
	server := MCPSocketRecordingTestServer new.
	[
		server port: port.
		server start.
		self assert: (self waitUntil: [ server lastListenError isNotNil ] forMilliseconds: 3000).
		self deny: server isListening.
		occupiedSocket destroy.
		occupiedSocket := nil.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000) ] ensure: [
			server stop: false.
			occupiedSocket ifNotNil: [ occupiedSocket destroy ] ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testSocketSafeServerRunsDeferredActionsAfterCurrentResponse [

	| actions ran server |
	ran := false.
	server := MCPSocketSafeZnServer new.
	actions := OrderedCollection new.
	MCPPostResponseActions value: actions during: [
			MCPPostResponseActions defer: [ ran := true ].
			self deny: ran ].
	server runPostResponseActions: actions.
	self assert: ran.
	ran := false.
	server runPostResponseActions: actions.
	self deny: ran
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testSocketSafeServerSurvivesRepeatedStartStopCycles [

	| server |
	server := MCPSocketSafeZnServer new.
	server bindingAddress: #[ 127 0 0 1 ].
	[
		10 timesRepeat: [
				server port: 0.
				server start.
				self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
				server stop: false.
				self deny: server isRunning.
				self deny: server isListening.
				self assertEmpty: server connections ] ] ensure: [ server stop: false ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testSocketSafeServerTreatsSocketErrorsAsConnectionTermination [

	| exceptionSet |
	exceptionSet := MCPSocketSafeZnServer new readRequestTerminationExceptionSet.
	self assert: (exceptionSet handles: SocketError new)
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartOnPortAnswersTheServerAlreadyThere [
	"Two servers cannot share a port, so asking for a port is asking for the server on it."

	| running found |
	running := self mcpWithoutObservabilityExport
		           port: 0;
		           start;
		           yourself.
	[
		found := MCP startOnPort: running port.
		self assert: found identicalTo: running.
		self assert: found isListening ] ensure: [ running stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartOnPortMakesOneWhenTheImageHasNoneThere [

	| port made |
	port := self aFreePort.
	made := nil.
	[
		made := MCP startOnPort: port.
		self assert: made port equals: port.
		self assert: made isListening ] ensure: [ self stopAndForget: made ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartOnPortStartsAServerItFindsStopped [

	| stopped found |
	stopped := self mcpWithoutObservabilityExport
		           port: 0;
		           start;
		           yourself.
	stopped stop.
	[
		found := MCP startOnPort: stopped port.
		self assert: found identicalTo: stopped.
		self assert: found isRunning ] ensure: [ stopped stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartOnPortZeroMakesANewServerEveryTime [
	"Port 0 asks for any free port, so it names no particular server."

	| first second |
	first := nil.
	second := nil.
	[
		first := MCP startOnPort: 0.
		second := MCP startOnPort: 0.
		self deny: first identicalTo: second.
		self deny: first port equals: second port ] ensure: [
			self stopAndForget: first.
			self stopAndForget: second ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartRegistersServerForImageStartup [

	| port server |
	server := self mcpWithoutObservabilityExport.
	[
		server port: 0.
		server start.
		port := server port.
		self assert: (ZnServer managedServers anySatisfy: [ :each | each class = MCPSocketSafeZnServer and: [ each port = port ] ]).
		server stop.
		self deny: (ZnServer managedServers anySatisfy: [ :each | each class = MCPSocketSafeZnServer and: [ each port = port ] ]) ]
		ensure: [ server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartingAListeningServerKeepsItsListener [
	"Code that saved the image during a call continues when that image starts again, and has Zinc start every server it manages, even one that was started in the meantime. Stopping that one first would lose a call it was about to accept."

	| listener poller server |
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: 0.
	[
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		listener := server serverSocket.
		poller := server socketPoller.
		server start.
		self assert: server serverSocket identicalTo: listener.
		self assert: server socketPoller identicalTo: poller.
		self assert: server isListening ] ensure: [ server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartingAServerDuringItsStartKeepsOneListener [
	"An image that starts again has two processes start the same server: the script that made it, and the code that saved the image. Each would take away the socket of the other, and leave one that nothing accepts from: a call to it waits forever."

	| server |
	server := self aServerOnAFreePort.
	[
		self start: server andInTheMiddle: [ server start ].
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		self assert: ((self processesOf: server) collect: [ :each | each name ] as: Array) sorted equals: {
				server serverProcessName.
				(server serverProcessName , ' socket poller') } ] ensure: [ self stopEveryProcessOf: server ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartingAServerGivenAnotherAddressListensThere [

	| listener server |
	server := self aServerOnAFreePort.
	[
		server bindingAddress: nil.
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		listener := server serverSocket.
		server bindingAddress: #[ 127 0 0 1 ].
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		self deny: server serverSocket identicalTo: listener ] ensure: [ server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartingAServerWhoseProcessEndedListensAgain [
	"A socket that listens is not enough: nothing accepts what connects to it."

	| listener server |
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: 0.
	[
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		server process terminate.
		"Ending the process closed its socket, so open one that nothing accepts from."
		server initializeServerSocket.
		listener := server serverSocket.
		self assert: server isListening.
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		self deny: server process isTerminated.
		self deny: server serverSocket identicalTo: listener ] ensure: [ server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStartingAServerWhoseSocketPollerIsSuspendedReplacesIt [
	"Without it, the server answers only while the image has nothing else to do."

	| poller server |
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: 0.
	[
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		poller := server socketPoller.
		poller suspend.
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		self assert: poller isTerminated.
		self deny: server socketPoller identicalTo: poller ] ensure: [ server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStoppingAServerDuringItsStartStopsIt [

	| server |
	server := self aServerOnAFreePort.
	[
		self start: server andInTheMiddle: [ server stop ].
		self assertEmpty: (self processesOf: server).
		self deny: server isListening ] ensure: [ self stopEveryProcessOf: server ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStoppingOneServerKeepsOtherListening [

	| first second |
	first := self mcpWithoutObservabilityExport.
	second := self mcpWithoutObservabilityExport.
	[
		first
			port: 0;
			start.
		second
			port: 0;
			start.
		first stop.
		self deny: first isListening.
		self assert: second isListening ] ensure: [
			second stop.
			first stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStoppingServerClosesActiveConnections [

	| clientStream server |
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: 0.
	[
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		clientStream := SocketStream openConnectionToHost: #[ 127 0 0 1 ] port: server port.
		self assert: (self waitUntil: [ server connections isNotEmpty ] forMilliseconds: 3000).
		server stop.
		self deny: server isRunning.
		self assertEmpty: server connections ] ensure: [
			clientStream ifNotNil: [ clientStream close ].
			server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testStoppingServerStopsBindRetryLoop [
	"The retry loop runs in the listener's process, so a stopped server whose listener has ended never binds the port once it is free."

	| listener occupiedSocket port server |
	occupiedSocket := ZnNetworkingUtils serverSocketOn: 0.
	port := occupiedSocket port.
	server := MCPSocketSafeZnServer new.
	[
		server port: port.
		server start.
		self assert: (self waitUntil: [ server lastListenError isNotNil ] forMilliseconds: 3000).
		self deny: server isListening.
		listener := server process.
		server stop: false.
		occupiedSocket destroy.
		occupiedSocket := nil.
		self assert: listener isTerminated.
		self deny: server isRunning.
		self deny: server isListening ] ensure: [
			server stop: false.
			occupiedSocket ifNotNil: [ occupiedSocket destroy ] ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testTheSocketsOfAServerStayInTheImage [
	"The one it listens on and those of its connections."

	| client server |
	OSPlatform current isWindows ifTrue: [ ^ self skip ].
	server := self aServerOnAFreePort.
	[
		server start.
		self assert: (self waitUntil: [ server isListening ] forMilliseconds: 3000).
		self assert: (MCPSocketDescriptor of: server serverSocket) isClosedOnExec.
		client := SocketStream openConnectionToHost: #[ 127 0 0 1 ] port: server port.
		self assert: (self waitUntil: [ server connections isNotEmpty ] forMilliseconds: 3000).
		self assert: (MCPSocketDescriptor of: server connections anyOne socket) isClosedOnExec ] ensure: [
			client ifNotNil: [ client close ].
			server stop ]
]

{ #category : 'tests' }
MCPServerLifecycleTest >> testUnstartedServersNobodyHoldsAreNotListed [
	"The heap is the registry. A class-side collection would answer all five forever, and a weak one would answer them until they happened to be collected."

	| listed |
	listed := MCP allServers size.

	5 timesRepeat: [ self mcpWithoutObservabilityExport port: 1234 ].

	self assert: MCP allServers size equals: listed
]

{ #category : 'private' }
MCPServerLifecycleTest >> waitUntil: conditionBlock forMilliseconds: milliseconds [

	| attempts delay |
	delay := Delay forMilliseconds: 5.
	attempts := milliseconds // 5 max: 1.
	attempts timesRepeat: [
			conditionBlock value ifTrue: [ ^ true ].
			delay wait ].
	^ conditionBlock value
]
