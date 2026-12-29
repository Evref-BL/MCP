Extension { #name : 'UnhandledError' }

{ #category : '*MCP' }
UnhandledError >> mcpResume [
	"The default action of a warning raises me when no one handles the warning, and Pharo then opens a debugger, where a person may proceed. A tool proceeds, since the code only warned."

	self mcpResumesAtToolBoundary ifFalse: [ ^ self pass ].
	^ self resume: nil
]

{ #category : '*MCP' }
UnhandledError >> mcpResumesAtToolBoundary [
	"Raised for an error, I am a failure as the error is."

	^ self exception isKindOf: Notification
]
