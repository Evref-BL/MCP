"
A scope that counts how many times its methods were gathered, and can run a block each time, once they are: what happens in the image while a tool works on them.
"
Class {
	#name : 'MCPCountingScopeQuery',
	#superclass : 'MCPCompiledMethodScopeQuery',
	#instVars : [
		'methodsCount',
		'gatheredBlock'
	],
	#category : 'MCP-Tests-Support',
	#package : 'MCP-Tests',
	#tag : 'Support'
}

{ #category : 'initialization' }
MCPCountingScopeQuery >> initialize [

	super initialize.
	methodsCount := 0.
	gatheredBlock := [ ]
]

{ #category : 'querying' }
MCPCountingScopeQuery >> methods [

	| methods |
	methodsCount := methodsCount + 1.
	methods := super methods.
	gatheredBlock value.
	^ methods
]

{ #category : 'accessing' }
MCPCountingScopeQuery >> methodsCount [

	^ methodsCount
]

{ #category : 'accessing' }
MCPCountingScopeQuery >> whenGathered: aBlock [

	gatheredBlock := aBlock
]
