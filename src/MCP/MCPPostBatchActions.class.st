"
The actions that the target of a batch running in this process defers until every target of the call has run, nil outside a batch.

A tool tells what its call changed once the call has changed all of it: method_compile critiques each method once the last source has compiled, so that a send to a method that a later source defines does not read as a send nothing implements. A call with one target runs what it defers at once.
"
Class {
	#name : 'MCPPostBatchActions',
	#superclass : 'DynamicVariable',
	#category : 'MCP-Tools',
	#package : 'MCP',
	#tag : 'Tools'
}

{ #category : 'deferring' }
MCPPostBatchActions class >> defer: aBlock [
	"Run once every target of the batch running has run; at once outside a batch, as in a call with one target."

	self value ifNil: [ aBlock value ] ifNotNil: [ :actions | actions add: aBlock ]
]
