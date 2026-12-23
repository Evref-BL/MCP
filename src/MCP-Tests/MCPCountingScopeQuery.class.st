"
A scope that counts how many times its methods were gathered.
"
Class {
	#name : 'MCPCountingScopeQuery',
	#superclass : 'MCPCompiledMethodScopeQuery',
	#instVars : [
		'methodsCount'
	],
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'initialization' }
MCPCountingScopeQuery >> initialize [

	super initialize.
	methodsCount := 0
]

{ #category : 'querying' }
MCPCountingScopeQuery >> methods [

	methodsCount := methodsCount + 1.
	^ super methods
]

{ #category : 'accessing' }
MCPCountingScopeQuery >> methodsCount [

	^ methodsCount
]
