"
The lock that Pharo takes to look for a symbol or to add one, where it has such a lock.

A process that takes the lock again waits for itself. So code that an exception signalled from outside runs, such as a time limit's, cannot make a symbol while the stack below it holds the lock, and neither can any other process.
"
Class {
	#name : 'MCPSymbolTableLock',
	#superclass : 'Object',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'testing' }
MCPSymbolTableLock class >> isHeldIn: aContextOrNil [
	"Whether code at the top of the stack of aContextOrNil runs under the lock, or waits for it. The code the lock protects is short, so only the top is looked at."

	| lock |
	aContextOrNil ifNil: [ ^ false ].
	lock := self semaphoreClass ifNil: [ ^ false ] ifNotNil: [ :class | class singleInstance ].
	^ (aContextOrNil stackOfSize: 20) anySatisfy: [ :each | each receiver == lock ]
]

{ #category : 'private' }
MCPSymbolTableLock class >> semaphoreClass [
	"Nil in a Pharo whose symbol table has no lock."

	^ self environment at: #SymbolTableSemaphore ifAbsent: [ nil ]
]

{ #category : 'evaluating' }
MCPSymbolTableLock class >> value: aBlock interrupting: aContextOrNil [
	"Answer what aBlock answers, run above the stack of aContextOrNil. When that stack holds the lock, symbols are made without it meanwhile, as Pharo's own switch allows."

	(self isHeldIn: aContextOrNil) ifFalse: [ ^ aBlock value ].
	self semaphoreClass disable.
	^ aBlock ensure: [ self semaphoreClass enable ]
]
