Extension { #name : 'MCPClassCommand' }

{ #category : '*MCP-IDE-Compatibility-From14' }
MCPClassCommand >> compilingUndeclaredVariables: aBlock [
	"From Pharo 14, a method that reads an undeclared variable is refused, but the class builder compiles it: what aBlock compiles is compiled as the builder does. A forced change can leave such a method, and refusing it would stop the changes that follow halfway."

	^ aBlock
		  on: OCCompilationError
		  do: [ :error |
				  | ast |
				  ast := error mcpCompilationAst.
				  error resumeUnchecked: (ast methodNode methodClass compiler
						   source: ast source;
						   permitUndeclared: true;
						   compileOrFail) ]
]
