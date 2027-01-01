"
I am a scope of the whole image whose classes the test chooses. I signal an error when all the methods are read, to prove that a search for implementors looks only in the classes.

## Variables

### Instance variables

- **behaviors** (`Collection of Behavior`): the classes and metaclasses that the search sees.
"
Class {
	#name : 'MCPMethodSearchImageScopeQueryTestDouble',
	#superclass : 'MCPCompiledMethodScopeQuery',
	#instVars : [
		'behaviors'
	],
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests-Resources'
}

{ #category : 'private - scope' }
MCPMethodSearchImageScopeQueryTestDouble >> allMethods [

	self error: 'Image-scope implementor lookup should use behaviors instead of scanning all methods.'
]

{ #category : 'private - scope' }
MCPMethodSearchImageScopeQueryTestDouble >> allMethodsDo: aBlock [

	self error: 'Image-scope implementor lookup should use behaviors instead of scanning all methods.'
]

{ #category : 'accessing' }
MCPMethodSearchImageScopeQueryTestDouble >> behaviors [

	^ behaviors ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPMethodSearchImageScopeQueryTestDouble >> behaviors: aCollection [

	behaviors := aCollection
]
