Extension { #name : 'EpEvent' }

{ #category : '*MCP-IDE' }
EpEvent >> mcpChangeHistoryEntryKind [

	^ 'other'
]

{ #category : '*MCP-IDE' }
EpEvent >> mcpIsImageSave [
	"Whether the image was saved here, its session going on after it: what the session wrote before is the image's own from then on."

	^ false
]

{ #category : '*MCP-IDE' }
EpEvent >> mcpIsMethodRemoval [
	"Whether the event removed a method, which the history can bring back."

	^ false
]

{ #category : '*MCP-IDE' }
EpEvent >> mcpRestoresNameAmong: someRenamedClasses [
	"Whether the event gave one of someRenamedClasses, an MCPLostRenamedClasses, the name the lost sessions had given it."

	^ false
]
