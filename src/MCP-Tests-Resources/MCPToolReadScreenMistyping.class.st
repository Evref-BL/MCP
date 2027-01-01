"
A screen reader whose own code sends a mistyped selector, as a slip in a tool would.
"
Class {
	#name : 'MCPToolReadScreenMistyping',
	#superclass : 'MCPToolReadScreen',
	#category : 'MCP-Tests-Resources-Catalog',
	#package : 'MCP-Tests-Resources',
	#tag : 'Catalog'
}

{ #category : 'private - user interface' }
MCPToolReadScreenMistyping >> targetMorphNamed: aTitle [

	^ Morph new adMorph: Morph new
]
