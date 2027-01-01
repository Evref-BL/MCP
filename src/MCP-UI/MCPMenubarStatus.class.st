"
The entry of the menubar that says whether this image runs an MCP server and on which port, and opens the MCP servers window.

The menubar is built once and keeps what it was built with, so I update its entry when a server starts or stops listening. Zinc announces both, and does so too when it starts the servers of a saved image again, which goes through no start of MCP.
"
Class {
	#name : 'MCPMenubarStatus',
	#superclass : 'Object',
	#traits : 'TMCPServerStatusDisplay',
	#classTraits : 'TMCPServerStatusDisplay classTrait',
	#instVars : [
		'servers'
	],
	#category : 'MCP-UI-Menubar',
	#package : 'MCP-UI',
	#tag : 'Menubar'
}

{ #category : 'class initialization' }
MCPMenubarStatus class >> initialize [

	self subscribe
]

{ #category : 'world menu' }
MCPMenubarStatus class >> menuCommandOn: aBuilder [
	"After Help, whose order is 99. The target is what updateItemIn: knows the entry by."

	<worldMenu>
	| status |
	status := self on: MCP runningServers.
	(aBuilder item: #MCPStatus)
		label: status label;
		iconName: status iconName;
		help: status help;
		order: 100;
		target: self;
		selector: #openServers
]

{ #category : 'instance creation' }
MCPMenubarStatus class >> on: someServers [

	^ self new
		  servers: someServers;
		  yourself
]

{ #category : 'world menu' }
MCPMenubarStatus class >> openServers [

	MCPServersPresenter open
]

{ #category : 'event handling' }
MCPMenubarStatus class >> refresh [
	"The socket's process announces, and only the UI process may change the world."

	self currentWorld defer: [ self updateMenubarsIn: self currentWorld ]
]

{ #category : 'class initialization' }
MCPMenubarStatus class >> subscribe [

	ZnLogEvent announcer unsubscribe: self.
	ZnLogEvent announcer weak
		when: ZnServerSocketBoundEvent send: #refresh to: self;
		when: ZnServerSocketReleasedEvent send: #refresh to: self
]

{ #category : 'event handling' }
MCPMenubarStatus class >> updateMenubarsIn: aWorld [

	aWorld submorphs
		select: [ :each | each isKindOf: MenubarMorph ]
		thenDo: [ :each | (self on: MCP runningServers) updateItemIn: each ]
]

{ #category : 'accessing' }
MCPMenubarStatus >> help [

	servers ifEmpty: [ ^ 'No MCP server is running. Click to open the MCP servers.' ].
	^ String streamContents: [ :stream |
			  servers
				  do: [ :each | stream << 'Port ' << each port printString << ': ' << (self serverStatusValueFor: each) ]
				  separatedBy: [ stream cr ].
			  stream
				  cr;
				  << 'Click to open the MCP servers.' ]
]

{ #category : 'accessing' }
MCPMenubarStatus >> iconName [
	"The icon the servers window gives the server, or the first one that does not listen."

	servers ifEmpty: [ ^ self serverStatusIconNameForRunning: false listening: false ].
	^ self serverStatusIconNameFor: (servers detect: [ :each | each isListening not ] ifNone: [ servers first ])
]

{ #category : 'accessing' }
MCPMenubarStatus >> label [

	servers ifEmpty: [ ^ 'MCP' ].
	^ String streamContents: [ :stream |
			  stream << 'MCP: '.
			  servers size = 1
				  ifTrue: [ stream << servers first port printString ]
				  ifFalse: [ stream << servers size printString << ' servers' ] ]
]

{ #category : 'accessing' }
MCPMenubarStatus >> servers: someServers [

	servers := someServers
]

{ #category : 'updating' }
MCPMenubarStatus >> updateItemIn: aMenubar [
	"Building the menubar again would run the menu methods of every package, where an error quits a headless image, and close the menu the user has open. The icon comes after the contents, which clear it."

	aMenubar submorphs select: [ :each | (each isKindOf: MenubarItemMorph) and: [ each target == self class ] ] thenDo: [ :each |
			each
				contents: self label;
				icon: (self iconNamed: self iconName);
				setBalloonText: self help;
				updateLayoutInDockingBar ]
]
