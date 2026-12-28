"
I stand in an evaluation for a class that does not exist when the code is compiled, and that the code itself brings. I look the name up each time the code reads it, and signal MCPMissingName when nothing has that name by then.

	(MCPNameToCome named: #OrderedCollection) read ""OrderedCollection""
"
Class {
	#name : 'MCPNameToCome',
	#superclass : 'LiteralVariable',
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'meta-object-protocol' }
MCPNameToCome >> read [

	^ self class environment at: self name ifAbsent: [
			  MCPMissingName new
				  name: self name;
				  signal ]
]
