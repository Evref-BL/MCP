"
Tests that a client which searches its tools itself is shown every tool but tool_search, tool_get and tool_call, and that every other client keeps the defaults.

Such a client lists the tools by name and loads a schema when its model looks for one, so listing every tool costs it little and the catalog's own search would be a second one behind its own. MCP keeps no session: the client is the one a modern request's _meta names, else the last to initialize.
"
Class {
	#name : 'MCPSearchingClientTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Registries',
	#package : 'MCP-Tests',
	#tag : 'Registries'
}

{ #category : 'private' }
MCPSearchingClientTest >> as: aClientName version: aVersion do: aBlock [
	"Run aBlock as a modern request from that client runs."

	^ MCPRequestMeta
		  value: { (MCP modernClientInfoKey -> (self clientNamed: aClientName version: aVersion)) } asDictionary
		  during: aBlock
]

{ #category : 'private' }
MCPSearchingClientTest >> catalogToolNames [

	^ #( 'tool_search' 'tool_get' 'tool_call' )
]

{ #category : 'private' }
MCPSearchingClientTest >> clientNamed: aClientName version: aVersion [

	^ {
		  ('name' -> aClientName).
		  ('version' -> aVersion) } asDictionary
]

{ #category : 'tests' }
MCPSearchingClientTest >> testAClientThatSearchesIsShownEveryToolButTheCatalogs [

	| registry listed |
	registry := MCPToolRegistry default.
	listed := self as: 'claude-code' version: '2.1.334' do: [ registry advertisedToolNames ].
	self assert: listed asSet equals: (registry toolNames asSet reject: [ :each | self catalogToolNames includes: each ]).
	self as: 'claude-code' version: '2.1.334' do: [
			self assert: ((registry contractForToolNamed: 'repository_search') at: #exposure) equals: 'static'.
			self assert: ((registry contractForToolNamed: 'tool_search') at: #exposure) equals: 'discoverable' ]
]

{ #category : 'tests' }
MCPSearchingClientTest >> testALegacyClientIsTheLastToInitialize [
	"A legacy client says who it is only in initialize."

	| server listed |
	server := self mcpWithoutObservabilityExport.
	server onInitialize: '2025-06-18' clientInfo: (self clientNamed: 'codex-mcp-client' version: '0.155.0').
	listed := (server rpcToolsList at: #tools) collect: [ :each | each at: #name ].
	self denyEmpty: listed.
	self denyCollection: listed includesAny: self catalogToolNames.
	self assert: (listed includes: 'repository_search')
]

{ #category : 'tests' }
MCPSearchingClientTest >> testAMissingToolPointsToToolSearchOnlyWhereItIsListed [

	| registry message |
	registry := MCPToolRegistry default.
	message := [
		           registry contractForToolNamed: 'zzqx'.
		           nil ]
		           on: MCPCommandError
		           do: [ :error | error return: error messageText ].
	self assert: (message includesSubstring: 'tool_search').
	message := self as: 'claude-code' version: '2.1.334' do: [
			           [
				           registry contractForToolNamed: 'zzqx'.
				           nil ]
				           on: MCPCommandError
				           do: [ :error | error return: error messageText ] ].
	self assert: (message beginsWith: 'No MCP tool named zzqx.').
	self deny: (message includesSubstring: 'tool_search')
]

{ #category : 'tests' }
MCPSearchingClientTest >> testAModernRequestNamesItsOwnClient [
	"Another client may have initialized last: a request that says who it is is answered for that client."

	| server listed |
	server := self mcpWithoutObservabilityExport.
	server onInitialize: '2025-06-18' clientInfo: (self clientNamed: 'claude-code' version: '2.1.334').
	listed := self as: 'opencode' version: '2.2.7' do: [ (server rpcToolsList at: #tools) collect: [ :each | each at: #name ] ].
	self assertCollection: listed includesAll: self catalogToolNames.
	self deny: (listed includes: 'repository_search')
]

{ #category : 'tests' }
MCPSearchingClientTest >> testAServerConfiguredInCodeKeepsItsTools [

	| registry |
	registry := MCPToolRegistry default.
	registry advertiseTools: #( 'class_get' 'tool_search' ).
	self
		assertCollection: (self as: 'claude-code' version: '2.1.334' do: [ registry advertisedToolNames ])
		hasSameElements: #( 'class_get' 'tool_search' )
]

{ #category : 'tests' }
MCPSearchingClientTest >> testAntigravitySearchesItsTools [
	"Antigravity gives its model the tools' names and keeps each schema in a file the model reads when it needs it. The version it gives is not its release's, so any will do."

	#( 'v1.0.0' nil ) do: [ :each |
			self
				assert: (MCPToolRegistry searchesToolsItself: (self clientNamed: 'antigravity-client' version: each))
				description: each printString ]
]

{ #category : 'tests' }
MCPSearchingClientTest >> testCodexSearchesFromTheReleaseThatPutToolsBehindItsSearch [

	#( '0.142.2' '0.155.0' '1.0.0' '0.143.0-alpha.1' ) do: [ :each |
		self assert: (MCPToolRegistry searchesToolsItself: (self clientNamed: 'codex-mcp-client' version: each)) description: each ].
	#( '0.142.1' '0.99.9' nil 'unknown' ) do: [ :each |
			self
				deny: (MCPToolRegistry searchesToolsItself: (self clientNamed: 'codex-mcp-client' version: each))
				description: each printString ].
	self deny: (MCPToolRegistry searchesToolsItself: nil)
]

{ #category : 'tests' }
MCPSearchingClientTest >> testInstructionsNameOnlyWhatTheClientIsShown [
	"The sentence sending a model to tool_search is left out for a client that is not shown it, and the workflows still name only tools it is shown."

	| server instructions named |
	server := self mcpWithoutObservabilityExport.
	self assert: (server discoveryInstructions includesSubstring: 'tool_search').
	self as: 'claude-code' version: '2.1.334' do: [
			instructions := server discoveryInstructions.
			named := (instructions substrings: ' ,.;:()') select: [ :each | each includes: $_ ].
			self denyEmpty: named.
			self denyCollection: named includesAny: self catalogToolNames.
			self assertEmpty: (named reject: [ :each | server advertisedToolNames includes: each ]) ]
]

{ #category : 'tests' }
MCPSearchingClientTest >> testOtherClientsKeepTheDefaults [
	"OpenCode loads every schema outside code mode, and a client this server does not know may too."

	| registry defaults |
	registry := MCPToolRegistry default.
	defaults := registry advertisedToolNames.
	self assertCollection: defaults includesAll: self catalogToolNames.
	self assert: defaults size < registry toolNames size.
	#( 'opencode' 'plexus' 'some-client' ) do: [ :each |
		self assert: (self as: each version: '1.0.0' do: [ registry advertisedToolNames ]) equals: defaults ]
]

{ #category : 'tests' }
MCPSearchingClientTest >> testTheUsersChoiceStillMovesTheDefaults [

	| registry |
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice advertise: #( 'tool_search' ) unadvertise: #( 'critique_run' )).
	self as: 'claude-code' version: '2.1.334' do: [
			self assert: (registry isToolAdvertisedNamed: 'tool_search').
			self deny: (registry isToolAdvertisedNamed: 'critique_run').
			self assert: (registry isToolAdvertisedNamed: 'repository_search').
			self deny: (registry isToolAdvertisedNamed: 'tool_get') ]
]
