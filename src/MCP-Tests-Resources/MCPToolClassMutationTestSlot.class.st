"
A slot with an argument, its default, which a definition gives as count => MCPToolClassMutationTestSlot default: 5. Unlike InitializedSlot, it compares on every Pharo: on Pharo 10, InitializedSlot's = sends default, which it does not understand, so a class holding one cannot change there.
"
Class {
	#name : 'MCPToolClassMutationTestSlot',
	#superclass : 'InstanceVariableSlot',
	#instVars : [
		'default'
	],
	#category : 'MCP-Tests-Resources-Mutations',
	#package : 'MCP-Tests-Resources',
	#tag : 'Mutations'
}

{ #category : 'comparing' }
MCPToolClassMutationTestSlot >> = other [

	^ super = other and: [ default = other default ]
]

{ #category : 'accessing' }
MCPToolClassMutationTestSlot >> default [

	^ default
]

{ #category : 'accessing' }
MCPToolClassMutationTestSlot >> default: anObject [

	default := anObject
]

{ #category : 'comparing' }
MCPToolClassMutationTestSlot >> hash [

	^ super hash bitXor: default hash
]
