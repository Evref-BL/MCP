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
	"The default action may signal notifications of its own, and a handler is suspended while its block runs, so those would otherwise escape the handler that resumes me: Deprecation>>defaultAction logs, and logging signals DeprecationPerformedNotification.

	A warning is where that value is an error rather than a value. Warning>>defaultAction treats the absence of a handler as one and raises, and a deprecation reaches the same line in an image set to raise them, so code that only warned would fail. The default action still runs, for the log a deprecation writes, and what it raises instead of answering is dropped.

	An error that the default action signals itself, as Metacello's does for two versions of a project, goes to the handlers of the code that signalled me first, as it would have without a tool call. So does any other exception that is no notification, such as a halt or the failure of an assertion, which is no Error, and a time limit that runs out meanwhile, which is a notification that only the code that set the limit can answer: resumed here, it would be lost. It is handed to them as it is, with nothing unwound, so that its stack still says where it was signalled. They run within whatever the tool set up around me, so aBlock takes the block that runs them, and can put that aside meanwhile."

	| handOver |
	handOver := [ :exception | aBlock value: [ signalContext nextHandlerContext handleSignal: exception ] ].
	^ self resume: ([
			   [
				   [
					   [ self mcpDefaultAction ]
						   on: TimedOut
						   do: handOver ]
					   on: Notification
					   do: [ :nested | nested mcpResume ] ]
				   on: UnhandledError
				   do: [ :unhandled | unhandled return: nil ] ]
			   on: Exception - Notification
			   do: handOver)
]

{ #category : '*MCP' }
Notification >> mcpResumedDescription [
	"How a tool that resumed me with mcpResume reports me: my description, unless that says something other than what resuming me did."

	^ self mcpTextFrom: [ self description ]
]

{ #category : '*MCP' }
Notification >> mcpResumesAtToolBoundary [
	"A notification is not a failed call, so the boundary around a tool call resumes it."

	^ true
]
