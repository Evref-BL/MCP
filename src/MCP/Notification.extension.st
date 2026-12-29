Extension { #name : 'Notification' }

{ #category : '*MCP' }
Notification >> mcpDefaultAction [
	"The value a tool resumes me with: what the image would have done had nobody handled me, unless that is to ask a person, whom a tool call has none of."

	^ self defaultAction
]

{ #category : '*MCP' }
Notification >> mcpResume [
	"Resumes me with the value the image itself would have produced."

	^ self mcpResumeHandlingErrorsWith: [ :handling | handling value ]
]

{ #category : '*MCP' }
Notification >> mcpResumeHandlingErrorsWith: aBlock [
	"Sent in the handler of a tool. The default action may signal more: a deprecation logs, which signals a notification, and Metacello raises an error for two versions of a project. All of it goes to the handlers of the code that signalled me first, as it would have without a tool call, and only then to the tool. They run within whatever the tool set up around me, so aBlock takes the block that runs them, and can put that aside meanwhile."

	^ self resume: (MCPResumption of: self surrounding: aBlock) value
]

{ #category : '*MCP' }
Notification >> mcpResumedDescription [
	"How a tool that resumed me with mcpResume reports me: my description, unless that says something other than what resuming me did."

	^ self mcpTextFrom: [ self description ]
]

{ #category : '*MCP' }
Notification >> mcpResumedText [
	"As mcpResumedDescription, without the name of my class."

	^ self mcpTextFrom: [ self messageText ]
]

{ #category : '*MCP' }
Notification >> mcpResumesAtToolBoundary [
	"A notification is not a failed call, so the boundary around a tool call resumes it."

	^ true
]
