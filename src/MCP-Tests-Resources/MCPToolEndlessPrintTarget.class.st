"
A value whose printing never ends, as a cyclic structure's or a stream's can, unless whoever prints it stops at a limit.
"
Class {
	#name : 'MCPToolEndlessPrintTarget',
	#superclass : 'Object',
	#category : 'MCP-Tests-Resources-Evaluate',
	#package : 'MCP-Tests-Resources',
	#tag : 'Evaluate'
}

{ #category : 'printing' }
MCPToolEndlessPrintTarget >> printOn: aStream [

	[ true ] whileTrue: [ aStream nextPutAll: 'endless ' ]
]
