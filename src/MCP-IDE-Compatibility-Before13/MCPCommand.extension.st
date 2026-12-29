Extension { #name : 'MCPCommand' }

{ #category : '*MCP-IDE-Compatibility-Before13' }
MCPCommand >> signallingDeprecationsFirstDuring: aBlock [
	"A deprecated name rewrites the method that sends it before it signals, unless the image is set to rewrite nothing."

	^ MCPSenderRewritingSwitch offDuring: aBlock
]
