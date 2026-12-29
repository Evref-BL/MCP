Extension { #name : 'MCPCommand' }

{ #category : '*MCP-IDE-Compatibility-From13' }
MCPCommand >> signallingDeprecationsFirstDuring: aBlock [
	"A deprecated name signals here before it rewrites the method that sends it, so that a handler can prevent that."

	^ aBlock value
]
