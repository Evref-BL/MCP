Extension { #name : 'IceRepository' }

{ #category : '*MCP-IDE' }
IceRepository >> mcpHasCheckout [
	"Whether anything is where the repository is registered. A load from a remote registers one with no location, and a deleted checkout leaves its location holding nothing."

	^ self location ifNil: [ false ] ifNotNil: [ :aReference | aReference exists ]
]

{ #category : '*MCP-IDE' }
IceRepository >> mcpIsAttached [
	"Whether my checkout is the user's own, which MCP registered as it was. Iceberg makes and moves the others itself."

	^ false
]

{ #category : '*MCP-IDE' }
IceRepository >> mcpLocationString [
	"Where the repository is, as the repository tools name it: empty for one registered without a location."

	^ self location ifNil: [ '' ] ifNotNil: [ :aReference | aReference pathString ]
]
