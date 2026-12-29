"
Zinc server used by MCP HTTP transport.

It treats socket errors while reading a request as connection termination. This matters after image restart because serialized connection processes can resume invalid native sockets; they should close quietly instead of opening a debugger.

Any other error reading a request answers it as a request that could not be read, in JSON-RPC, and an error Zinc lets through while serving a connection ends that connection, logged, so that nothing a client sends can quit a headless image.

It also owns the socket it listens on, rather than letting ZnNetworkingUtils create one it drops when binding fails, so retrying on a port another process holds costs nothing.

While it runs, a process of its own tells the virtual machine to read its sockets every few milliseconds. The machine reads them only when told to, which the idle process does once nothing else runs, so code computing below the calls, an evaluation or a process forked below it, would otherwise keep every call from being accepted, read or answered until it ended.
"
Class {
	#name : 'MCPSocketSafeZnServer',
	#superclass : 'ZnManagingMultiThreadedServer',
	#instVars : [
		'lastListenError',
		'listeningAddress',
		'socketPoller',
		'startingAndStopping'
	],
	#category : 'MCP-Transport',
	#package : 'MCP',
	#tag : 'Transport'
}

{ #category : 'class initialization' }
MCPSocketSafeZnServer class >> initialize [
	"A version that did not keep its sockets in the image may have started the servers that run while this one is loaded."

	self allSubInstancesDo: [ :each | each keepSocketsInTheImage ]
]

{ #category : 'request handling' }
MCPSocketSafeZnServer >> executeOneRequestResponseOn: stream [

	| actions shouldStop |
	actions := OrderedCollection new.
	shouldStop := MCPCurrentConnection
		              value: stream
		              during: [ MCPPostResponseActions value: actions during: [ super executeOneRequestResponseOn: stream ] ].
	self runPostResponseActions: actions.
	^ shouldStop
]

{ #category : 'request handling' }
MCPSocketSafeZnServer >> executeRequestResponseLoopOn: stream [
	"An error Zinc lets through while serving a connection ends that connection, logged. Unhandled in the worker, it would quit a headless image for what one client sent; only a server in debug mode, in an image that can open a debugger, lets it through."

	[ super executeRequestResponseLoopOn: stream ]
		on: Error
		do: [ :error |
				(self debugMode and: [ Smalltalk isInteractive ]) ifTrue: [ error pass ].
				self logServerHandlerError: error ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> handleErrorDuringListen: anError [

	lastListenError := anError mcpMessageText.
	self releaseServerSocketAfterSocketError
]

{ #category : 'private' }
MCPSocketSafeZnServer >> initialSocketRestartDelayMilliseconds [

	^ 250
]

{ #category : 'initialization' }
MCPSocketSafeZnServer >> initialize [
	"Make the lock now, so that two first starts cannot make one each."

	super initialize.
	self startingAndStopping
]

{ #category : 'private' }
MCPSocketSafeZnServer >> initializeServerSocket [
	"Zinc creates the socket inside ZnNetworkingUtils and loses it when binding fails, leaving its three external semaphores registered. A server retrying on a port another process holds fills the external object table within seconds, after which nothing in the image can open a socket. Owning the socket here means a failed attempt destroys it."

	| socket |
	socket := self newServerSocket.
	[
		self keepInTheImage: socket.
		self refuseAHeldPort.
		ZnNetworkingUtils default setServerSocketOptions: socket.
		self refuseToSharePortOf: socket.
		self bindingAddress
			ifNil: [ socket listenOn: self port backlogSize: ZnNetworkingUtils listenBacklogSize ]
			ifNotNil: [ :address | socket listenOn: self port backlogSize: ZnNetworkingUtils listenBacklogSize interface: address ].
		(self listensAsAsked: socket) ifFalse: [ SocketError signal: 'Cannot listen on port ' , self port printString ] ] ifCurtailed: [
		socket destroy ].
	serverSocket := socket.
	listeningAddress := self bindingAddress.
	lastListenError := nil.
	"Binding to port 0 asks the OS for a port, so read back the one it gave."
	self port isZero ifTrue: [ self optionAt: #port put: serverSocket port ].
	self logServerSocketBound
]

{ #category : 'private' }
MCPSocketSafeZnServer >> isAlive: aProcess [
	"Whether it runs or waits. A process stopped in a debugger is suspended."

	aProcess ifNil: [ ^ false ].
	^ (aProcess isTerminated or: [ aProcess isTerminating or: [ aProcess isSuspended ] ]) not
]

{ #category : 'testing' }
MCPSocketSafeZnServer >> isListening [
	"As Zinc answers it, but reading the socket once: the listening process can let go of it between two reads."

	| socket |
	socket := serverSocket ifNil: [ ^ false ].
	^ [ socket isValid and: [ socket localPort = self port ] ]
		  on: SocketError
		  do: [ false ]
]

{ #category : 'testing' }
MCPSocketSafeZnServer >> isTakingConnections [
	"Whether the socket listens, at the address asked for, and both processes are alive. Without the listener, nothing accepts a connection. Without the poller, a call waits until the image has nothing else to do."

	^ self isListening and: [
		  listeningAddress = self bindingAddress and: [ (self isAlive: process) and: [ self isAlive: socketPoller ] ] ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> keepInTheImage: aSocket [
	"A program started from the image gets the sockets open then and keeps them as long as it runs: the port could not be listened on again after a save, and a client would wait on a connection nobody serves. A server that cannot prevent it still serves."

	(OSPlatform current isWindows or: [ aSocket isValid not ]) ifTrue: [ ^ self ].
	[ (MCPSocketDescriptor of: aSocket) closeOnExec ]
		on: Error
		do: [ :error | self logServerHandlerError: error ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> keepSocketsInTheImage [
	"The one it listens on and those of its connections."

	serverSocket ifNotNil: [ :socket | self keepInTheImage: socket ].
	self connections copy do: [ :each | each socket ifNotNil: [ :socket | self keepInTheImage: socket ] ]
]

{ #category : 'accessing' }
MCPSocketSafeZnServer >> lastListenError [
	"What stopped the last listening attempt, so a caller that gave up waiting can say why. Cleared once the server binds."

	^ lastListenError
]

{ #category : 'request handling' }
MCPSocketSafeZnServer >> listenLoop [
	"An error while listening, a socket's or any other while accepting a connection, ends this attempt, and the supervisor loop makes another. Unhandled in the listening process, it would quit a headless image."

	^ [
		  super listenLoop.
		  false ]
		  on: Error
		  do: [ :error |
				  self handleErrorDuringListen: error.
				  true ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> maximumSocketRestartDelayMilliseconds [

	^ 2000
]

{ #category : 'private' }
MCPSocketSafeZnServer >> newProcess: aBlock at: aPriority named: aString [

	^ aBlock newProcess
		  priority: aPriority;
		  name: aString;
		  yourself
]

{ #category : 'private' }
MCPSocketSafeZnServer >> newServerSocket [
	"The socket a listening attempt binds, named so a test can see the one an attempt created."

	^ Socket newTCP
]

{ #category : 'private' }
MCPSocketSafeZnServer >> pollSockets [
	"The virtual machine reads its sockets only when the image relinquishes the processor, which the idle process does once nothing else runs. Code computing below this process, an evaluation or a process forked below it, would keep every call from being accepted, read or answered until it ended. Woken at this priority, above all of it, this process tells the machine to read them."

	| microseconds |
	microseconds := self socketReadingMicroseconds.
	[
		(Delay forMilliseconds: self socketPollingMilliseconds) wait.
		ProcessorScheduler relinquishProcessorForMicroseconds: microseconds ] repeat
]

{ #category : 'request handling' }
MCPSocketSafeZnServer >> readRequest: stream timing: timing [
	"Zinc answers a request it cannot read only when it fails as Zinc expects. A reader that signals a plain error instead, for a Content-Length or a chunk size that is not a number, or a gzip body that is not gzip, would leave it unhandled in the worker. Any error reading a request, but the connection failing or ending, is a request that could not be read, answered as one."

	| unreadable request |
	request := [ super readRequest: stream timing: timing ]
		           on: Error
		           do: [ :error |
				           ((self readRequestBadExceptionSet handles: error) or: [
					            (self readRequestTerminationExceptionSet handles: error) or: [ NetworkError handles: error ] ]) ifTrue: [
					           error pass ].
				           unreadable := error.
				           nil ].
	unreadable ifNotNil: [ ^ ZnParseError signal: unreadable messageText ].
	^ request
]

{ #category : 'private' }
MCPSocketSafeZnServer >> readRequestTerminationExceptionSet [

	^ super readRequestTerminationExceptionSet , SocketError
]

{ #category : 'private' }
MCPSocketSafeZnServer >> refuseAHeldPort [
	"Windows lets this server listen beside another one whose addresses include one of its own, unless both ask for the same address. The table of listeners tells."

	(OSPlatform current isWindows and: [ self port > 0 ]) ifFalse: [ ^ self ].
	(MCPWindowsListeners current holdPort: self port at: self bindingAddress) ifTrue: [
		SocketError signal: ('Cannot listen on port {1}: another server listens there' format: { self port }) ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> refuseToSharePortOf: aSocket [
	"The virtual machine sets SO_REUSEADDR on each socket it makes. On Windows that lets the socket listen at an address and port where another one listens, and a call then reaches either of them. On the other systems it only lets a server listen again on a port that a closed connection still holds, which Windows allows without it."

	OSPlatform current isWindows ifTrue: [ aSocket setOption: 'SO_REUSEADDR' value: 0 ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> releaseServerSocketAfterSocketError [
	"No error may leave this method. The listening process sends it while it handles one, and another would quit a headless image."

	| socket |
	socket := serverSocket.
	[ self releaseServerSocket ]
		on: Error
		do: [ :ignored |
				serverSocket := nil.
				socket ifNotNil: [ socket destroy ] ]
]

{ #category : 'request handling' }
MCPSocketSafeZnServer >> restartableListenLoop [
	"Keep waiting for the port, because a server told to listen on one that another process holds starts listening when that process lets go. The wait doubles, so a held port is not hammered for as long as the image runs, while the first retry is still immediate enough for a socket that died under a running server."

	| milliseconds |
	milliseconds := self initialSocketRestartDelayMilliseconds.
	[ self listenLoop ] whileTrue: [
			(Delay forMilliseconds: milliseconds) wait.
			milliseconds := self socketRestartDelayAfter: milliseconds ]
]

{ #category : 'private - post response' }
MCPSocketSafeZnServer >> runPostResponseActions: actions [

	| actionsToRun |
	actionsToRun := actions copy.
	actions removeAll.
	actionsToRun do: [ :action |
			[ action value ]
				on: Error
				do: [ :error | self logServerHandlerError: error ] ]
]

{ #category : 'accessing' }
MCPSocketSafeZnServer >> socketPoller [
	"The process that tells the virtual machine to read its sockets while the server runs."

	^ socketPoller
]

{ #category : 'private' }
MCPSocketSafeZnServer >> socketPollingMilliseconds [
	"How often the sockets are read while code computes below the calls. Accepting, reading and answering a call each take a read."

	^ 20
]

{ #category : 'private' }
MCPSocketSafeZnServer >> socketReadingMicroseconds [
	"How long the virtual machine may wait for its sockets at each read: not at all. The one of Pharo 9 on Windows finds nothing in less than a millisecond, so there code runs slower while the server does."

	^ (OSPlatform current isWindows and: [ SystemVersion current major < 10 ])
		  ifTrue: [ 1000 ]
		  ifFalse: [ 0 ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> socketRestartDelayAfter: milliseconds [
	"Double the wait between attempts, up to the longest the server should go without noticing that the port came free."

	^ milliseconds * 2 min: self maximumSocketRestartDelayMilliseconds
]

{ #category : 'private' }
MCPSocketSafeZnServer >> socketStreamOn: aSocket [

	self keepInTheImage: aSocket.
	^ super socketStreamOn: aSocket
]

{ #category : 'public' }
MCPSocketSafeZnServer >> start [
	"Start the listener in a small supervisor loop. If a saved image resumes with invalid socket state, retry with a fresh socket instead of staying running but not listening. The socket poller runs at the priority calls are served at, above every evaluation and every process an evaluation forks.

	A server that takes connections already is left as it is. Code that saved the image during a call continues when that image starts again, and has Zinc start every server it manages, even one that was started in the meantime. Stopping that one first, as Zinc does, would lose a call it was about to accept.

	Each process is kept before it runs. The listener has a higher priority than most callers, so it runs before this method goes on. A start that is cut there must not leave a listener that this server does not know."

	self startingAndStopping critical: [
			self isTakingConnections ifTrue: [ ^ self ].
			self stop: false.
			self class default = self ifTrue: [ self register ].
			process := self newProcess: [ self restartableListenLoop ] at: Processor highIOPriority named: self serverProcessName.
			process resume.
			socketPoller := self
				                newProcess: [ self pollSockets ]
				                at: Processor lowIOPriority
				                named: self serverProcessName , ' socket poller'.
			socketPoller resume.
			self logStarted ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> startingAndStopping [
	"The lock that each start and stop holds, so that one ends before the next begins. An image that starts again can have two processes start the same server at once. Without the lock, each takes away the socket of the other, and one socket stays open with nothing to accept from it: a call to it waits forever.

	It is made here only for a server made before this class had it."

	^ startingAndStopping ifNil: [ startingAndStopping := Mutex new ]
]

{ #category : 'public' }
MCPSocketSafeZnServer >> stop: unregister [
	"Stopping for good closes the open connections. Zinc's restart, around every image save, only stops listening: the connection of the call that saved stays open, and its worker answers after the save."

	self startingAndStopping critical: [
			socketPoller ifNotNil: [
					socketPoller terminate.
					socketPoller := nil ].
			(process isNil and: [ serverSocket isNil ]) ifTrue: [
					unregister ifTrue: [
							self unregister.
							self closeConnections ].
					^ self ].
			process ifNotNil: [
					process terminate.
					process := nil ].
			unregister ifTrue: [ self unregister ].
			self closeDelegate.
			self releaseServerSocketAfterSocketError.
			unregister ifTrue: [ self closeConnections ].
			self logStopped ]
]

{ #category : 'private' }
MCPSocketSafeZnServer >> unreadableRequestErrorFor: anException [
	"The JSON-RPC error answering a request that could not be read, naming no request: one too large to read, or a body that is not UTF-8 or a request that is not HTTP, which is a parse error."

	| error |
	error := (ZnEntityTooLarge handles: anException)
		         ifTrue: [
				         JRPCErrorObject
					         code: -32000
					         message:
					         ('Request Entity Too Large: a request body may hold at most {1} bytes.' format:
						          { self maximumEntitySize }) ]
		         ifFalse: [
				         JRPCErrorObject code: -32700 message: ((ZnCharacterEncodingError handles: anException)
						          ifTrue: [ 'Parse error: the body is not UTF-8.' ]
						          ifFalse: [ 'Parse error: the request is not HTTP this server reads.' ]) ].
	^ STONJSON toString: (JRPCErrorResponseObject id: nil error: error) asJRPCJSON
]

{ #category : 'private' }
MCPSocketSafeZnServer >> writeResponseBad: anException on: stream timing: timing [
	"A request that could not be read is still answered in JSON-RPC, so a client reads why the way it reads any other error: 413 for one too large to read, 400 for any other. The connection is closed after, as Zinc closes it."

	| response |
	response := ZnResponse new
		            statusLine: ((ZnEntityTooLarge handles: anException)
				             ifTrue: [ ZnStatusLine code: 413 ]
				             ifFalse: [ ZnStatusLine badRequest ]);
		            headers: ZnHeaders defaultResponseHeaders;
		            entity: (ZnEntity json: (self unreadableRequestErrorFor: anException));
		            yourself.
	response setConnectionClose.
	self writeResponseSafely: response on: stream timing: timing
]
