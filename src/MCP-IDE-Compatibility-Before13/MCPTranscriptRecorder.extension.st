Extension { #name : 'MCPTranscriptRecorder' }

{ #category : '*MCP-IDE-Compatibility-Before13' }
MCPTranscriptRecorder >> forwardNewLine [
	"Before Pharo 13, the Transcript I replace may be a ThreadSafeTranscript, which ends a line with cr alone."

	replaced cr
]

{ #category : '*MCP-IDE-Compatibility-Before13' }
MCPTranscriptRecorder >> stepGlobal [
	"Before Pharo 13, the world loop steps the Transcript, which I am while an evaluation runs."

	replaced stepGlobal
]
