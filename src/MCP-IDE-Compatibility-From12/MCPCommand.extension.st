Extension { #name : 'MCPCommand' }

{ #category : '*MCP-IDE-Compatibility-From12' }
MCPCommand >> doItCompiler [
	"A compiler for an expression standing alone, as evaluate: compiles it."

	^ Smalltalk compiler
		  isScripting: true;
		  yourself
]
