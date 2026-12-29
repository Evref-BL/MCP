Extension { #name : 'Object' }

{ #category : '*MCP' }
Object >> asMCPStructureCallToolResult [

	^ MCPStructureCallToolResult content: self
]

{ #category : '*MCP' }
Object >> mcpSignalerContext [

	^ nil
]

{ #category : '*MCP' }
Object >> mcpTextFrom: aBlock [
	"The text aBlock reads from this failure, an exception or a compiler's notice, cut when it is long. A failure may compute its text when asked, from the objects it holds, and that can fail in turn: the text then says so, and the failure being described is still the one the caller hears of."

	^ [ aBlock value ifNil: [ '' ] ifNotNil: [ :text | MCPFailureText cut: text asString ] ]
		  on: Error
		  do: [ :error | error return: ('<unreadable: {1}>' format: { error class name }) ]
]
