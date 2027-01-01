"
Tests what the menubar says of the MCP servers an image runs, and that it is told when that changes.
"
Class {
	#name : 'MCPMenubarStatusTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-UI-Tests-Menubar',
	#package : 'MCP-UI-Tests',
	#tag : 'Menubar'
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
MCPMenubarStatusTest >> testTheEntryIsSubscribedOnceLoaded [

	self assert: (ZnLogEvent announcer hasSubscriber: MCPMenubarStatus)
]

{ #category : 'tests' }
MCPMenubarStatusTest >> testTheEntryIsUpdatedInPlace [
	"The menubar around it is not built again, which would close the menu the user has open."

	| menubar other item |
	menubar := MenubarMorph new.
	menubar
		add: 'Help'
		icon: nil
		help: 'Some help'
		subMenu: nil
		action: (MessageSend receiver: self selector: #yourself)
		keyText: nil;
		add: 'MCP'
		icon: nil
		help: 'None'
		subMenu: nil
		action: (MessageSend receiver: MCPMenubarStatus selector: #openServers)
		keyText: nil.
	other := menubar submorphs first.
	item := menubar submorphs last.

	(MCPMenubarStatus on: { (self serverOnPort: 4000 listening: true) }) updateItemIn: menubar.

	self assert: menubar submorphs last identicalTo: item.
	self assert: item contents equals: 'MCP: 4000'.
	self assert: item icon isNotNil.
	self assert: (item balloonText asString includesSubstring: 'Port 4000: running').
	self assert: item width >= item minWidth.
	self assert: other contents equals: 'Help'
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
	self assert: item target identicalTo: MCPMenubarStatus.
	self assert: (MCPMenubarStatus class >> #menuCommandOn: hasPragmaNamed: #worldMenu)
]
