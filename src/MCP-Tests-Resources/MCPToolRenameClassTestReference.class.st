"
Fixture class that references the class renamed by rename tests.
"
Class {
	#name : 'MCPToolRenameClassTestReference',
	#superclass : 'Object',
	#category : 'MCP-Tests-Resources-Mutations',
	#package : 'MCP-Tests-Resources',
	#tag : 'Mutations'
}

{ #category : 'instance creation' }
MCPToolRenameClassTestReference >> newReferencedInstance [

	^ MCPToolRenameClassTestOriginal new
]

{ #category : 'accessing' }
MCPToolRenameClassTestReference >> referencedClass [

	^ MCPToolRenameClassTestOriginal
]
