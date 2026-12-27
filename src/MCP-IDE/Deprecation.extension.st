Extension { #name : 'Deprecation' }

{ #category : '*MCP-IDE' }
Deprecation >> mcpDefaultAction [
	"A baseline is read by every Pharo version its project supports, and the name that replaces a deprecated one may be absent from the older ones. So a tool call leaves its source as it is, where the default action would rewrite it."

	self mcpKeepBaselineSource.
	^ super mcpDefaultAction
]

{ #category : '*MCP-IDE' }
Deprecation >> mcpKeepBaselineSource [
	"Have me rewrite nothing when a method of a baseline signalled me."

	| caller |
	context ifNil: [ ^ self ].
	caller := self contextOfSender ifNil: [ ^ self ].
	(caller methodClass inheritsFrom: BaselineOf) ifTrue: [ condition := [ :deprecation | false ] ]
]

{ #category : '*MCP-IDE' }
Deprecation >> mcpResumedDescription [

	self mcpKeepBaselineSource.
	^ super mcpResumedDescription
]
