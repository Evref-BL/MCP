"
Pharo rewrites the method that sends a deprecated name. While I hold a value, a deprecation signals before it does so: see MCPKeptDeprecation. A tool call then handles it and has nothing rewritten.

A tool call sets me for all it does. The processes that the running process forks have me too, and those that they fork in turn, because code may leave a process running after the call. No call handles the deprecations there, so I put a handler in each.

	MCPKeptSenders value: true during: [ [ self runTheCode ] fork ]

A save of the image is different. It stops the processes of Pharo and of the servers and starts them again, and they last as long as the image, or as one started from the file. They do not have me, whether the save tool or the code of a call saves.

Before Pharo 13, code that wants its senders rewritten takes my value away:

	MCPKeptSenders value: nil during: [ self runTheCode ]
"
Class {
	#name : 'MCPKeptSenders',
	#superclass : 'DynamicVariable',
	#category : 'MCP-Tools',
	#package : 'MCP',
	#tag : 'Tools'
}

{ #category : 'testing' }
MCPKeptSenders class >> isInheritable [
	"A process that has me gives me to those it forks."

	^ true
]

{ #category : 'accessing' }
MCPKeptSenders class >> rewritingClass [
	"The class of the deprecations that rewrite, which is Deprecation itself before Pharo 13."

	^ self environment at: #AutomaticRewriting ifAbsent: [ Deprecation ]
]

{ #category : 'inheriting' }
MCPKeptSenders >> installValue: anObject intoForked: newProcess from: ownerProcess [
	"SUnit puts a handler of its own under a process that a test forks, and leaves alone one that does not start with a block. So does this. It also takes a process that SUnit has changed, whose first frame then belongs to the process itself. A process that a save starts gets nothing."

	| start |
	self isForkedForASession ifTrue: [ ^ self ].
	super installValue: anObject intoForked: newProcess from: ownerProcess.
	anObject ifNil: [ ^ self ].
	start := newProcess suspendedContext.
	start sender ifNotNil: [ ^ self ].
	(start receiver isClosure or: [ start receiver == newProcess ]) ifFalse: [ ^ self ].
	newProcess
		on: self class rewritingClass
		do: [ :deprecation | self resume: deprecation ]
]

{ #category : 'testing' }
MCPKeptSenders >> isForkedForASession [
	"Whether Pharo forks the process to save the image, or to start something again after that. The class of each method is compared, and no receiver is asked anything: it may be any object."

	^ (thisContext findContextSuchThat: [ :each |
			   | class |
			   class := each compiledCode method methodClass.
			   class == SessionManager or: [ class == WorkingSession ] ]) isNotNil
]

{ #category : 'private' }
MCPKeptSenders >> resume: aDeprecation [
	"An image may raise its deprecations, which opens a debugger for a process that has no call around it, or quits an image without a window. Pharo raises none that rewrites the sender instead, so this one does not either."

	[ aDeprecation mcpResume ]
		on: UnhandledError
		do: [ :unhandled | unhandled mcpResume ]
]
