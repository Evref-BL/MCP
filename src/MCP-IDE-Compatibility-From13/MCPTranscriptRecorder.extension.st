Extension { #name : 'MCPTranscriptRecorder' }

{ #category : '*MCP-IDE-Compatibility-From13' }
MCPTranscriptRecorder >> forwardNewLine [
	"Before Pharo 15, the Transcript of an image with a window is a StThreadSafeTranscript, which ends a line with cr and does not understand newLine. Pharo 15 deprecates cr. The version is asked here rather than by a package of its own: an upgrade on Pharo 13 keeps the baseline it has, and would not load a new package."

	SystemVersion current major < 15
		ifTrue: [ replaced cr ]
		ifFalse: [ replaced newLine ]
]
