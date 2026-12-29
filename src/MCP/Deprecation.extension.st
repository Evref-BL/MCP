Extension { #name : 'Deprecation' }

{ #category : '*MCP' }
Deprecation class >> new [
	"During a tool call, one that signals before it rewrites the method that sent the deprecated name."

	^ (self == Deprecation and: [ MCPKeptSenders value isNotNil ])
		  ifTrue: [ MCPKeptDeprecation new ]
		  ifFalse: [ super new ]
]
