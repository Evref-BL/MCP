Extension { #name : 'EpEvent' }

{ #category : '*MCP-IDE' }
EpEvent >> mcpAddsClass [
	"Whether the event logs a class or a trait as added. Pharo 13 also logs so those it only builds again."

	^ false
]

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
EpEvent >> mcpKeepsDefinition [
	"Whether the event logs a class or a trait as modified, and says the same of it before and after."

	^ false
]

{ #category : '*MCP-IDE' }
EpEvent >> mcpRestoresNameAmong: someRenamedClasses [
	"Whether the event gave one of someRenamedClasses, an MCPLostRenamedClasses, the name the lost sessions had given it."

	^ false
]
