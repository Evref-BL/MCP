Extension { #name : 'MCPCommand' }

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPCommand >> doItCompiler [
	"A compiler for an expression standing alone, as evaluate: compiles it."

	^ Smalltalk compiler
		  noPattern: true;
		  yourself
]
