Extension { #name : 'MCPTranscriptRecorder' }

{ #category : '*MCP-IDE-Compatibility-From13' }
MCPTranscriptRecorder >> forwardNewLine [
	"Since Pharo 13, the Transcript I replace is a NonInteractiveTranscript, which ends a line with newLine: Pharo 15 deprecates its cr."

	replaced newLine
]
