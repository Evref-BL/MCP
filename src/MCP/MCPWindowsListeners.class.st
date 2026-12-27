"
The addresses and ports where a program of this computer listens on Windows, over TCP and IPv4.

Windows lets a socket listen at one address of a port while another one listens at every address of it, in either order, and also beside one that listens over IPv6 and IPv4 at once, as a Node server does by default. Linux refuses all of these. No option of a socket that the virtual machine knows refuses them on Windows, so a server asks me before it listens.

I read the table of Windows itself, the one netstat shows. A program that listens over IPv6 and IPv4 is in it at every address.

```
MCPWindowsListeners current holdPort: 7123 at: #[ 127 0 0 1 ].
""true when a program listens on port 7123 at 127.0.0.1 or at every address""
```
"
Class {
	#name : 'MCPWindowsListeners',
	#superclass : 'Object',
	#instVars : [
		'listeners'
	],
	#category : 'MCP-Transport',
	#package : 'MCP',
	#tag : 'Transport'
}

{ #category : 'instance creation' }
MCPWindowsListeners class >> current [
	"The listeners there are now."

	^ self new
		  readTable;
		  yourself
]

{ #category : 'private' }
MCPWindowsListeners >> addListenersOf: aTable [
	"A MIB_TCPTABLE: the number of rows, then rows of five numbers of four bytes, the state, the local address, the local port and the remote ones. Addresses and ports are in network order."

	1 to: (aTable unsignedLongAt: 1 bigEndian: false) do: [ :row |
			| start |
			start := 4 + (20 * (row - 1)).
			self addPort: (aTable unsignedShortAt: start + 9 bigEndian: true) at: (aTable copyFrom: start + 5 to: start + 8) ]
]

{ #category : 'adding' }
MCPWindowsListeners >> addPort: aPort at: anAddress [

	listeners add: aPort -> anAddress
]

{ #category : 'testing' }
MCPWindowsListeners >> holdPort: aPort at: anAddress [
	"Whether a socket that listens on aPort at anAddress would share calls with one of these. No address, or 0.0.0.0, is every address of this computer."

	^ listeners anySatisfy: [ :each |
		  each key = aPort and: [
			  each value = anAddress or: [ (self isEveryAddress: each value) or: [ self isEveryAddress: anAddress ] ] ] ]
]

{ #category : 'initialization' }
MCPWindowsListeners >> initialize [

	super initialize.
	listeners := OrderedCollection new
]

{ #category : 'private' }
MCPWindowsListeners >> isEveryAddress: anAddress [

	^ anAddress isNil or: [ anAddress allSatisfy: [ :each | each = 0 ] ]
]

{ #category : 'private - windows' }
MCPWindowsListeners >> readTable [
	"The number answered is 0, or ERROR_INSUFFICIENT_BUFFER with the size needed, which can have grown since the last call. After any other error there are no listeners here, and Windows still refuses a second one at the same address."

	| size status table |
	size := self zeroedBytes: 4.
	table := self zeroedBytes: 4.
	[
		size unsignedLongAt: 1 put: table size bigEndian: false.
		status := self readTableInto: table size: size.
		status = 122 ] whileTrue: [ table := self zeroedBytes: (size unsignedLongAt: 1 bigEndian: false) ].
	status = 0 ifTrue: [ self addListenersOf: table ]
]

{ #category : 'private - windows' }
MCPWindowsListeners >> readTableInto: aTable size: aSize [
	"The numbers are: no sorting, AF_INET, and TCP_TABLE_BASIC_LISTENER."

	^ self
		  ffiCall: #( uint GetExtendedTcpTable #( void #* aTable #, void #* aSize #, int 0 #, uint 2 #, int 0 #, uint 0 ) )
		  module: 'iphlpapi.dll'
]

{ #category : 'private' }
MCPWindowsListeners >> zeroedBytes: aSize [
	"Pinned, so that they stay where Windows writes them."

	^ (ByteArray new: aSize)
		  pinInMemory;
		  yourself
]
