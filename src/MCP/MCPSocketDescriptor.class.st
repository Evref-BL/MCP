"
I am the number under which a POSIX system knows a socket of the image, its file descriptor.

A program that the image starts gets every open descriptor of the image, and keeps them until it ends. With the socket a server listens on, it holds the port: the image that lets go of the socket for a save cannot listen there again, and calls reach a socket that nobody reads. A descriptor marked close-on-exec stays in the image.

```
descriptor := MCPSocketDescriptor of: Socket newTCP.
descriptor closeOnExec.
descriptor isClosedOnExec """"true""""
```

I read the descriptor where the socket plugin of the virtual machine keeps it, since no primitive answers it.
"
Class {
	#name : 'MCPSocketDescriptor',
	#superclass : 'Object',
	#instVars : [
		'number'
	],
	#category : 'MCP-Transport',
	#package : 'MCP',
	#tag : 'Transport'
}

{ #category : 'instance creation' }
MCPSocketDescriptor class >> of: aSocket [
	"The handle of a socket is a structure of the plugin: two numbers of four bytes, then a pointer to the plugin's own data, which starts with the descriptor. An invalid socket has no such data, and reading it would crash the image."

	aSocket isValid ifFalse: [ SocketError signal: 'An invalid socket has no descriptor' ].
	^ self new initializeNumber: ((aSocket socketHandle pointerAt: 9) signedLongAt: 1)
]

{ #category : 'actions' }
MCPSocketDescriptor >> closeOnExec [
	"Answer whether the system did it."

	^ (self ioctl: number request: self closeOnExecRequest) = 0
]

{ #category : 'private' }
MCPSocketDescriptor >> closeOnExecRequest [
	"FIOCLEX, whose number macOS and Linux define differently."

	^ OSPlatform current isMacOSX
		  ifTrue: [ 16r20006601 ]
		  ifFalse: [ 16r5451 ]
]

{ #category : 'private - ffi' }
MCPSocketDescriptor >> flagsOf: aDescriptor [
	"The number is F_GETFD, which takes no other argument."

	^ self ffiCall: #( int fcntl #( int aDescriptor #, int 1 ) ) module: LibC
]

{ #category : 'initialization' }
MCPSocketDescriptor >> initializeNumber: anInteger [

	number := anInteger
]

{ #category : 'private - ffi' }
MCPSocketDescriptor >> ioctl: aDescriptor request: aRequest [
	"Rather than fcntl with F_SETFD, whose flags are a variable argument: those go elsewhere than the others on macOS for ARM, and only recent Pharo versions can say so. This request takes none."

	^ self ffiCall: #( int ioctl #( int aDescriptor #, ulong aRequest ) ) module: LibC
]

{ #category : 'testing' }
MCPSocketDescriptor >> isClosedOnExec [
	"FD_CLOEXEC is the lowest bit of the flags."

	^ (self flagsOf: number) odd
]
