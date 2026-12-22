"
Tests what the menubar says of the MCP servers an image runs, and that it is told when that changes.
"
Class {
	#name : 'MCPMenubarStatusTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-UI-Tests',
	#package : 'MCP-UI-Tests'
}

{ #category : 'private' }
MCPMenubarStatusTest >> serverOnPort: aPortNumber listening: aBoolean [

	^ MCPServerStatusTestDouble port: aPortNumber listening: aBoolean
]

{ #category : 'private' }
MCPMenubarStatusTest >> startedServer [

	^ self mcpWithoutObservabilityExport
		  port: 0;
		  start;
		  yourself
]

{ #category : 'running' }
MCPMenubarStatusTest >> tearDown [

	MCPMenubarStatusTestDouble unsubscribe.
	super tearDown
]

{ #category : 'tests' }
MCPMenubarStatusTest >> testARunningServerShowsItsPort [

	| status |
	status := MCPMenubarStatus on: { (self serverOnPort: 4000 listening: true) }.

	self assert: status label equals: 'MCP: 4000'.
	self assert: status iconName equals: #testGreen.
	self assert: (status help includesSubstring: 'Port 4000: running')
]

{ #category : 'tests' }
MCPMenubarStatusTest >> testAServerThatDoesNotListenShowsAmongOthers [

	| status |
	status := MCPMenubarStatus on: {
			          (self serverOnPort: 4000 listening: true).
			          (self serverOnPort: 4001 listening: false) }.

	self assert: status iconName equals: #testRed.
	self assert: (status help includesSubstring: 'Port 4001: running, socket not listening')
]

{ #category : 'tests' }
MCPMenubarStatusTest >> testNoServerShowsNoPort [

	| status |
	status := MCPMenubarStatus on: #(  ).

	self assert: status label equals: 'MCP'.
	self assert: status iconName equals: #testNotRun
]

{ #category : 'tests' }
MCPMenubarStatusTest >> testSeveralServersShowTheirNumber [

	| status |
	status := MCPMenubarStatus on: {
			          (self serverOnPort: 4000 listening: true).
			          (self serverOnPort: 4001 listening: true) }.

	self assert: status label equals: 'MCP: 2 servers'.
	self assert: status iconName equals: #testGreen.
	#( 'Port 4000: running' 'Port 4001: running' ) do: [ :each | self assert: (status help includesSubstring: each) ]
]

{ #category : 'tests' }
MCPMenubarStatusTest >> testTheMenubarIsRefreshedWhenAServerStartsAndStops [

	| server started |
	MCPMenubarStatusTestDouble subscribe.
	server := self startedServer.
	[
		started := MCPMenubarStatusTestDouble refreshCount.
		self assert: started > 0 ] ensure: [ server stop ].

	self assert: MCPMenubarStatusTestDouble refreshCount > started
]

{ #category : 'tests' }
MCPMenubarStatusTest >> testTheMenubarIsRefreshedWhenZincStartsASavedServerAgain [
	"Around a save, Zinc stops the servers it manages and starts them again itself, without the start of MCP."

	| server zincServer |
	server := self startedServer.
	[
		zincServer := server server instVarNamed: #server.
		zincServer stop: false.
		MCPMenubarStatusTestDouble subscribe.
		zincServer start.
		self assert: (server waitUntilListeningForMilliseconds: 1000).
		self assert: MCPMenubarStatusTestDouble refreshCount > 0 ] ensure: [ server stop ]
]

{ #category : 'tests' }
MCPMenubarStatusTest >> testTheWorldMenuOffersTheStatus [

	| registration item |
	registration := PragmaMenuAndShortcutRegistration model: nil.
	MCPMenubarStatus menuCommandOn: registration.
	item := registration items detect: [ :each | (each instVarNamed: #item) = #MCPStatus ].

	self assert: (item instVarNamed: #label) equals: (MCPMenubarStatus on: MCP runningServers) label.
	self assert: (MCPMenubarStatus class >> #menuCommandOn: hasPragmaNamed: #worldMenu)
]
