"
Tests which listeners hold a port against another server, and that they are read from the table of Windows.

For example, `testAListenerAtOneAddressHoldsThePortForAServerAtEveryAddress` asks for a port held at 127.0.0.1.
"
Class {
	#name : 'MCPWindowsListenersTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Transport',
	#package : 'MCP-Tests',
	#tag : 'Transport'
}

{ #category : 'tests' }
MCPWindowsListenersTest >> testAListenerAtEveryAddressHoldsThePortForAnyServer [

	| listeners |
	listeners := MCPWindowsListeners new
		             addPort: 7123 at: #[ 0 0 0 0 ];
		             yourself.
	{
		nil.
		#[ 0 0 0 0 ].
		#[ 127 0 0 1 ].
		#[ 10 0 0 7 ] } do: [ :each | self assert: (listeners holdPort: 7123 at: each) description: each printString ].
	self deny: (listeners holdPort: 7124 at: nil)
]

{ #category : 'tests' }
MCPWindowsListenersTest >> testAListenerAtOneAddressHoldsThePortForAServerAtEveryAddress [
	"And for one at the same address, but not for one at another address."

	| listeners |
	listeners := MCPWindowsListeners new
		             addPort: 7123 at: #[ 127 0 0 1 ];
		             yourself.
	{
		nil.
		#[ 0 0 0 0 ].
		#[ 127 0 0 1 ] } do: [ :each | self assert: (listeners holdPort: 7123 at: each) description: each printString ].
	self deny: (listeners holdPort: 7123 at: #[ 10 0 0 7 ])
]

{ #category : 'tests' }
MCPWindowsListenersTest >> testReadsAddressesAndPortsOfATable [
	"Two rows, each with the state 2, which is listening: port 7123 at 127.0.0.1 and port 80 at every address."

	| listeners |
	listeners := MCPWindowsListeners new
		             addListenersOf: #[ 2 0 0 0 2 0 0 0 127 0 0 1 27 211 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 80 0 0 0 0 0 0 0 0 0 0 ];
		             yourself.
	self assert: (listeners holdPort: 7123 at: #[ 127 0 0 1 ]).
	self deny: (listeners holdPort: 7123 at: #[ 10 0 0 7 ]).
	self assert: (listeners holdPort: 80 at: #[ 10 0 0 7 ])
]

{ #category : 'tests' }
MCPWindowsListenersTest >> testReadsTheTableOfWindows [

	| port socket |
	OSPlatform current isWindows ifFalse: [ ^ self skip ].
	socket := Socket newTCP.
	[
		socket listenOn: 0 backlogSize: 1 interface: #[ 127 0 0 1 ].
		port := socket localPort.
		self assert: (MCPWindowsListeners current holdPort: port at: #[ 127 0 0 1 ]).
		self deny: (MCPWindowsListeners current holdPort: port at: #[ 10 0 0 7 ]) ] ensure: [ socket destroy ].
	self deny: (MCPWindowsListeners current holdPort: port at: #[ 127 0 0 1 ])
]
