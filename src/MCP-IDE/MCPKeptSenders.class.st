"
Pharo rewrites the sender of a deprecated name when no one handles the deprecation. While I hold a value, the processes that the running process forks resume a deprecation as a tool call does, which rewrites nothing, and so do those that they fork in turn. A tool sets me around the code of its caller, because that code may leave a process running after the call.

The process of the call itself needs nothing of me: the call handles the deprecations there.

	MCPKeptSenders value: true during: [ [ self runTheCode ] fork ]
"
Class {
	#name : 'MCPKeptSenders',
	#superclass : 'DynamicVariable',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'testing' }
MCPKeptSenders class >> isInheritable [
	"A process that has me gives me to those it forks."

	^ true
]

{ #category : 'inheriting' }
MCPKeptSenders >> installValue: anObject intoForked: newProcess from: ownerProcess [
	"SUnit puts a handler of its own under a process that a test forks, and leaves alone one that does not start with a block. So does this. It also takes a process that SUnit has changed, whose first frame then belongs to the process itself."

	| start |
	super installValue: anObject intoForked: newProcess from: ownerProcess.
	anObject ifNil: [ ^ self ].
	start := newProcess suspendedContext.
	start sender ifNotNil: [ ^ self ].
	(start receiver isClosure or: [ start receiver == newProcess ]) ifFalse: [ ^ self ].
	newProcess
		on: MCPRewrittenSenders rewritingClass
		do: [ :deprecation | self resume: deprecation ]
]

{ #category : 'private' }
MCPKeptSenders >> resume: aDeprecation [
	"An image may raise its deprecations, which opens a debugger for a process that has no call around it, or quits an image without a window. Pharo raises none that rewrites the sender instead, so this one does not either."

	[ aDeprecation mcpResume ]
		on: UnhandledError
		do: [ :unhandled | unhandled mcpResume ]
]
