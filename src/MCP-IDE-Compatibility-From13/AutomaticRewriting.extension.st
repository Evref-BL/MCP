Extension { #name : 'AutomaticRewriting' }

{ #category : '*MCP-IDE-Compatibility-From13' }
AutomaticRewriting >> mcpDefaultAction [
	"My default action may rewrite the method that sent the deprecated message. In a tool call that is a change nobody asked for, which an export then writes, and in a baseline it can name what the older Pharo versions lack. So the method stays as it is, and the caller reads my description."

	self mcpKeepSenderSource.
	^ super mcpDefaultAction
]

{ #category : '*MCP-IDE-Compatibility-From13' }
AutomaticRewriting >> mcpKeepSenderSource [
	"Have me rewrite nothing."

	condition := [ :deprecation | false ]
]

{ #category : '*MCP-IDE-Compatibility-From13' }
AutomaticRewriting >> mcpResumedDescription [

	self mcpKeepSenderSource.
	^ super mcpResumedDescription
]

{ #category : '*MCP-IDE-Compatibility-From13' }
AutomaticRewriting >> mcpResumedText [

	self mcpKeepSenderSource.
	^ super mcpResumedText
]
