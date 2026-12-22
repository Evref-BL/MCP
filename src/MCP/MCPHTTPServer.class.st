"
HTTP transport wrapper for the MCP JSON-RPC endpoint.

It configures a Zinc server, handles CORS and supported HTTP methods, decodes POST bodies through the message processor, and encodes JSON responses. Protocol dispatch belongs to MCPMessageProcessor and MCP, not to this transport class.
"
Class {
	#name : 'MCPHTTPServer',
	#superclass : 'JRPCHTTPServer',
	#instVars : [
		'eventStreams'
	],
	#category : 'MCP-Transport',
	#package : 'MCP',
	#tag : 'Transport'
}

{ #category : 'as yet unclassified' }
MCPHTTPServer class >> menuMcpPortOn: aBuilder [
	"Show, in the menubar after Help, the port of the running MCP server, or -- when none runs."

	<worldMenu>
	| port |
	port := MCPHTTPServer allInstances
		detect: [ :server | server isRunning ]
		ifFound: [ :server | server port printString ]
		ifNone: [ '--' ].
	(aBuilder item: #MCPPort)
		label: 'mcp: ' , port;
		order: 100;
		help: 'Port of the MCP server running in this image'
]

{ #category : 'event streams' }
MCPHTTPServer >> acceptedNotificationsFor: aFilter [
	"The notification methods this server agreed to carry, from the types the client asked for."

	^ (self acknowledgedFilterFor: aFilter) keys collect: [ :each | self listChangedMethodByFilterKey at: each ] as: Set
]

{ #category : 'event streams' }
MCPHTTPServer >> acknowledgedFilterFor: aFilter [
	"What the server agreed to, which the client compares with what it asked for."

	| acknowledged |
	acknowledged := Dictionary new.
	self listChangedMethodByFilterKey keysDo: [ :each |
		(aFilter at: each ifAbsent: [ false ]) = true ifTrue: [ acknowledged at: each put: true ] ].
	^ acknowledged
]

{ #category : 'event streams' }
MCPHTTPServer >> addEventStream: anEventStream [

	eventStreams add: anEventStream
]

{ #category : 'initialization' }
MCPHTTPServer >> answer: request with: response [

	(self hasValidOriginFor: request) ifFalse: [
			^ self
				  answerRefusal: response
				  statusLine: ZnStatusLine forbidden
				  error: (self refusalSaying: 'Forbidden: this server answers requests from a loopback origin only.') ].
	self configureResponse: response for: request.
	request method = #OPTIONS ifTrue: [ ^ self answerOptionsWith: response ].
	(self hasSupportedProtocolVersionFor: request) ifFalse: [ ^ self answerUnsupportedProtocolVersion: request with: response ].
	request method = #GET ifTrue: [ ^ self answerGet: request with: response ].
	request method = #POST ifTrue: [
			(self postAcceptsSupportedMediaTypes: request) ifFalse: [
					^ self
						  answerRefusal: response
						  statusLine: (ZnStatusLine code: 406)
						  error: (self refusalSaying: 'Not Acceptable: a POST must accept both application/json and text/event-stream.') ].
			(self postHasJSONContentType: request) ifFalse: [
					^ self
						  answerRefusal: response
						  statusLine: (ZnStatusLine code: 415)
						  error: (self refusalSaying: 'Unsupported Media Type: a POST must send application/json.') ].
			^ self answerPost: request with: response ].
	^ self answerMethodNotAllowedWith: response
]

{ #category : 'initialization' }
MCPHTTPServer >> answerGet: request with: response [
	"A GET that accepts text/event-stream opens a notification stream. A GET that does not has no business on this endpoint, and is told so rather than left to time out on an empty reply."

	| stream |
	(self getAcceptsEventStream: request) ifFalse: [ ^ self answerMethodNotAllowedWith: response ].
	stream := MCPEventStream new.
	self addEventStream: stream.
	^ self streamResponse: response for: stream
]

{ #category : 'initialization' }
MCPHTTPServer >> answerMethodNotAllowedWith: response [

	response headers at: #Allow put: 'POST, OPTIONS'.
	^ self
		  answerRefusal: response
		  statusLine: ZnStatusLine methodNotAllowed
		  error: (self refusalSaying: 'Method Not Allowed: send JSON-RPC requests with POST.')
]

{ #category : 'initialization' }
MCPHTTPServer >> answerOptionsWith: response [

	response statusLine: ZnStatusLine noContent.
	^ response
]

{ #category : 'initialization' }
MCPHTTPServer >> answerPost: request with: response [
	"A body that is no JSON-RPC message, a request, a notification, a response or a batch of them, is none the server can accept, answered with 400 as Streamable HTTP asks, and a JSON-RPC error saying why: an empty body or one that is not JSON is a parse error. The messages are handled with the protocol version the request's header names at hand, for whoever records them."

	| body mismatch payload |
	body := self bodyOf: request.
	mismatch := self headerMismatchFor: request body: body.
	mismatch ifNotNil: [ ^ self answerRefusal: response statusLine: ZnStatusLine badRequest error: mismatch ].
	(self isSubscriptionsListen: body) ifTrue: [ ^ self answerSubscriptionsListen: body with: response ].
	payload := MCPRequestProtocolVersion
		           value: (request headers at: 'MCP-Protocol-Version' ifAbsent: [ nil ])
		           during: [ self handleJSON: (request contents ifNil: [ '' ]) ].
	(payload isString and: [ payload isEmpty ]) ifTrue: [ ^ self answerWithoutBody: response statusLine: ZnStatusLine accepted ].
	response
		statusLine: ((body isDictionary or: [ body isArray ])
				 ifTrue: [ ZnStatusLine ok ]
				 ifFalse: [ ZnStatusLine badRequest ]);
		entity: (ZnEntity json: payload).
	^ response
]

{ #category : 'private - refusals' }
MCPHTTPServer >> answerRefusal: response statusLine: aStatusLine error: aJSONRPCError [
	"A refused request is still answered in JSON-RPC, so a client reads why the way it reads any other error, and the length it is told keeps it from waiting for more."

	response
		statusLine: aStatusLine;
		entity: (ZnEntity json: (self messageProcessor convertJRPCJsonableObjectToJSON: aJSONRPCError)).
	^ response
]

{ #category : 'initialization' }
MCPHTTPServer >> answerSubscriptionsListen: body with: response [
	"The response to this request is the stream itself, which stays open and carries the notifications the client opted in to. The acknowledgement goes first, before anything can be broadcast onto it."

	| stream filter |
	filter := (body at: 'params' ifAbsent: [ Dictionary new ]) at: 'notifications' ifAbsent: [ Dictionary new ].
	stream := MCPEventStream new
		          subscriptionId: (body at: 'id' ifAbsent: [ nil ]);
		          acceptedNotifications: (self acceptedNotificationsFor: filter);
		          yourself.
	stream write: (stream
			 notificationFor: 'notifications/subscriptions/acknowledged'
			 parameters: { ('notifications' -> (self acknowledgedFilterFor: filter)) } asDictionary).
	self addEventStream: stream.
	^ self streamResponse: response for: stream
]

{ #category : 'private - refusals' }
MCPHTTPServer >> answerUnsupportedProtocolVersion: request with: response [
	"Answered with the versions this server supports, so the client can retry with one of them."

	| error |
	error := MCPUnsupportedProtocolVersion new requestedVersion: (request headers at: 'MCP-Protocol-Version').
	^ self answerRefusal: response statusLine: ZnStatusLine badRequest error: (error asJRPCResponseWithId: nil) asJRPCJSON
]

{ #category : 'initialization' }
MCPHTTPServer >> answerWithoutBody: response statusLine: statusLine [

	response statusLine: statusLine.
	response headers at: #'Content-Length' put: '0'.
	^ response
]

{ #category : 'accessing' }
MCPHTTPServer >> bindingAddress [

	^ server bindingAddress
]

{ #category : 'accessing' }
MCPHTTPServer >> bindingAddress: anAddress [

	server bindingAddress: anAddress
]

{ #category : 'private - modern headers' }
MCPHTTPServer >> bodyOf: request [
	"Answer the parsed request body, or nil when it is not JSON at all. A body that cannot be parsed is the message processor's to refuse, not this check's."

	^ [ STONJSON fromString: request contents ] on: Error do: [ :error | error return: nil ]
]

{ #category : 'event streams' }
MCPHTTPServer >> broadcastNotification: aMethodName parameters: someParameters [
	"Offer the notification to every open listener and forget the ones whose client has gone. Each stream decides whether it agreed to carry this one, and tags it with its own subscription."

	self eventStreams copy do: [ :each |
			each isOpen
				ifTrue: [ each writeNotification: aMethodName parameters: someParameters ]
				ifFalse: [ eventStreams remove: each ifAbsent: [ nil ] ] ]
]

{ #category : 'event streams' }
MCPHTTPServer >> closeEventStreams [

	self eventStreams copy do: [ :each | each close ].
	eventStreams removeAll
]

{ #category : 'initialization' }
MCPHTTPServer >> configureResponse: response for: request [
	"A browser sends a header only when the answer to its preflight allows it, so every header a client sends is allowed, the two a modern request mirrors its method and name into among them."

	| origin |
	origin := request headers at: 'Origin' ifAbsent: [ nil ].
	origin ifNotNil: [
			response headers
				at: #'Access-Control-Allow-Origin' put: origin;
				at: #Vary put: 'Origin' ].
	response headers at: #'Access-Control-Allow-Methods' put: 'GET, POST, OPTIONS'.
	response headers
		at: #'Access-Control-Allow-Headers'
		put: 'accept, content-type, last-event-id, mcp-method, mcp-name, mcp-protocol-version, mcp-session-id'
]

{ #category : 'private - modern headers' }
MCPHTTPServer >> decodedHeaderValue: aValue [
	"A value that cannot travel as plain ASCII arrives wrapped in a sentinel, and has to be decoded before it can be compared with the body."

	| sentinelStart sentinelEnd |
	sentinelStart := '=?base64?'.
	sentinelEnd := '?='.
	((aValue beginsWith: sentinelStart) and: [ aValue endsWith: sentinelEnd ]) ifFalse: [ ^ aValue ].
	^ [
	  (ZnBase64Encoder new decode: (aValue copyFrom: sentinelStart size + 1 to: aValue size - sentinelEnd size)) utf8Decoded ]
		  on: Error
		  do: [ :error | error return: aValue ]
]

{ #category : 'accessing' }
MCPHTTPServer >> endpointPaths [
	"Where the endpoint answers: at the root, and at /mcp, the path many clients put after a server's address by default, with or without a slash after it."

	^ #( '/' '/mcp' '/mcp/' )
]

{ #category : 'event streams' }
MCPHTTPServer >> eventStreams [

	^ eventStreams ifNil: [ eventStreams := OrderedCollection new ]
]

{ #category : 'private - validation' }
MCPHTTPServer >> getAcceptsEventStream: request [

	| accept |
	accept := request headers at: 'Accept' ifAbsent: [ ^ false ].
	^ accept asLowercase includesSubstring: 'text/event-stream'
]

{ #category : 'private - validation' }
MCPHTTPServer >> hasSupportedProtocolVersionFor: request [

	| protocolVersion |
	protocolVersion := request headers at: 'MCP-Protocol-Version' ifAbsent: [ ^ true ].
	^ MCP supportedProtocolVersions includes: protocolVersion
]

{ #category : 'private - validation' }
MCPHTTPServer >> hasValidOriginFor: request [

	| origin |
	origin := request headers at: 'Origin' ifAbsent: [ ^ true ].
	^ self isAllowedOrigin: origin
]

{ #category : 'private - modern headers' }
MCPHTTPServer >> headerMismatchFor: request body: body [
	"Answer the error body for a modern request whose headers do not agree with its body, or nil when there is nothing to refuse. Legacy requests carry none of these headers and are not asked to."

	body isDictionary ifFalse: [ ^ nil ].
	(MCP isModernRequest: (body at: 'params' ifAbsent: [ nil ])) ifFalse: [ ^ nil ].
	^ [
		  self validateModernHeadersFor: request body: body.
		  nil ]
		  on: MCPHeaderMismatch
		  do: [ :error | error return: (error asJRPCResponseWithId: (body at: 'id' ifAbsent: [ nil ])) asJRPCJSON ]
]

{ #category : 'private - modern headers' }
MCPHTTPServer >> headerNamed: aName in: request [

	^ request headers at: aName ifAbsent: [ MCPHeaderMismatch signalMissing: aName ]
]

{ #category : 'initialization' }
MCPHTTPServer >> initialize [

	super initialize.
	eventStreams := OrderedCollection new.
	messageProcessor := MCPMessageProcessor new.
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: self defaultPort;
		delegate: (ZnValueDelegate with: [ :request | self respondTo: request ])
]

{ #category : 'private - validation' }
MCPHTTPServer >> isAllowedOrigin: originString [

	| host url |
	url := [ ZnUrl fromString: originString ]
		       on: Error
		       do: [ ^ false ].
	(#( http https ) includes: url scheme) ifFalse: [ ^ false ].
	host := url host ifNil: [ ^ false ].
	^ #( 'localhost' '127.0.0.1' '::1' ) includes: host asLowercase
]

{ #category : 'testing' }
MCPHTTPServer >> isListening [

	^ server isListening
]

{ #category : 'testing' }
MCPHTTPServer >> isRunning [

	^ server isRunning
]

{ #category : 'testing' }
MCPHTTPServer >> isSubscriptionsListen: body [

	body isDictionary ifFalse: [ ^ false ].
	^ (body at: 'method' ifAbsent: [ nil ]) = 'subscriptions/listen'
]

{ #category : 'accessing' }
MCPHTTPServer >> lastListenError [

	^ server lastListenError
]

{ #category : 'event streams' }
MCPHTTPServer >> listChangedMethodByFilterKey [
	"The notifications a client may opt in to, by the key it names each with. resourceSubscriptions is absent because no resource here can say it changed, and the revision has the acknowledgement omit what the server does not support."

	^ Dictionary new
		  at: 'toolsListChanged' put: 'notifications/tools/list_changed';
		  at: 'promptsListChanged' put: 'notifications/prompts/list_changed';
		  at: 'resourcesListChanged' put: 'notifications/resources/list_changed';
		  yourself
]

{ #category : 'accessing' }
MCPHTTPServer >> localUrl [

	^ server localUrl
]

{ #category : 'private - modern headers' }
MCPHTTPServer >> nameHeaderSourceIn: body [
	"The body field Mcp-Name mirrors: the thing the call names. Only the three methods that name something carry it."

	| params |
	params := body at: 'params' ifAbsent: [ ^ nil ].
	params isDictionary ifFalse: [ ^ nil ].
	^ (#( 'tools/call' 'prompts/get' ) includes: (body at: 'method' ifAbsent: [ '' ]))
		  ifTrue: [ params at: 'name' ifAbsent: [ nil ] ]
		  ifFalse: [ (body at: 'method' ifAbsent: [ '' ]) = 'resources/read' ifTrue: [ params at: 'uri' ifAbsent: [ nil ] ] ]
]

{ #category : 'private - validation' }
MCPHTTPServer >> postAcceptsSupportedMediaTypes: request [

	| accept |
	accept := request headers at: 'Accept' ifAbsent: [ ^ false ].
	accept := accept asLowercase.
	^ (accept includesSubstring: 'application/json') and: [ accept includesSubstring: 'text/event-stream' ]
]

{ #category : 'private - validation' }
MCPHTTPServer >> postHasJSONContentType: request [

	| contentType |
	contentType := request headers at: 'Content-Type' ifAbsent: [ ^ false ].
	^ contentType asLowercase beginsWith: 'application/json'
]

{ #category : 'as yet unclassified' }
MCPHTTPServer >> refreshMenubar [
	"The menubar shows the port of the running server (see MCPHTTPServer class>>menuMcpPortOn:); rebuild it in the UI process."

	UIManager default defer: [ MenubarMorph reset ]
]

{ #category : 'private - refusals' }
MCPHTTPServer >> refusalSaying: aMessage [
	"The JSON-RPC error answering a request refused before its body is read. It names no request, and its code is from the range JSON-RPC leaves to servers."

	^ (JRPCErrorResponseObject id: nil error: (JRPCErrorObject code: -32000 message: aMessage)) asJRPCJSON
]

{ #category : 'initialization' }
MCPHTTPServer >> respondTo: request [
	"A path the endpoint is not at is not found, which is said in JSON-RPC as every refusal is."

	| response |
	response := ZnResponse new
		            statusLine: ZnStatusLine ok;
		            headers: ZnHeaders defaultResponseHeaders;
		            yourself.
	(self endpointPaths includes: request uri pathPrintString) ifFalse: [
			^ self
				  answerRefusal: response
				  statusLine: ZnStatusLine notFound
				  error: (self refusalSaying: 'Not Found: this server answers at /mcp.') ].
	^ self answer: request with: response
]

{ #category : 'starting' }
MCPHTTPServer >> start [

	server register.
	server start.
	self refreshMenubar
]

{ #category : 'starting' }
MCPHTTPServer >> stop [
	"A listener parked on its queue would otherwise keep its process alive after the server is gone."

	| result |
	self closeEventStreams.
	result := super stop.
	self refreshMenubar.
	^ result
]

{ #category : 'initialization' }
MCPHTTPServer >> streamResponse: response for: aStream [
	"A stream that stays open has no length: Zinc would write the entity's nil length as the header Content-Length: nil, which a strict client refuses. It goes in chunks instead, which a client reads as they come and which end it cleanly. X-Accel-Buffering keeps a reverse proxy from holding events in a buffer, which would break the point of a stream."

	response
		statusLine: ZnStatusLine ok;
		entity: (MCPEventStreamEntity on: aStream).
	response headers
		clearContentLength;
		at: #'Transfer-Encoding' put: 'chunked';
		at: #'Cache-Control' put: 'no-cache';
		at: #Connection put: 'keep-alive';
		at: #'X-Accel-Buffering' put: 'no'.
	^ response
]

{ #category : 'private - modern headers' }
MCPHTTPServer >> validate: aHeaderName in: request matches: aBodyValue [

	| headerValue |
	headerValue := self decodedHeaderValue: (self headerNamed: aHeaderName in: request).
	headerValue = aBodyValue ifFalse: [
		MCPHeaderMismatch signalName: aHeaderName header: headerValue doesNotMatch: aBodyValue ]
]

{ #category : 'private - modern headers' }
MCPHTTPServer >> validateModernHeadersFor: request body: body [
	"Every modern request mirrors its method and version into headers, and the three that name something mirror that too."

	self
		validate: 'MCP-Protocol-Version'
		in: request
		matches: (MCP requestedProtocolVersionIn: (body at: 'params' ifAbsent: [ nil ])).
	self validate: 'Mcp-Method' in: request matches: (body at: 'method' ifAbsent: [ nil ]).
	(self nameHeaderSourceIn: body) ifNotNil: [ :named | self validate: 'Mcp-Name' in: request matches: named ]
]
