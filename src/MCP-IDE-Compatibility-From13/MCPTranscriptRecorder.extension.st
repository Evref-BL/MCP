Extension { #name : 'MCPTranscriptRecorder' }

{ #category : '*MCP-IDE-Compatibility-From13' }
MCPTranscriptRecorder >> forwardNewLine [
	"Before Pharo 15, the Transcript of an image with a window does not understand newLine. Pharo 15 deprecates cr."

	SystemVersion current major < 15
		ifTrue: [ replaced cr ]
		ifFalse: [ replaced newLine ]
]
