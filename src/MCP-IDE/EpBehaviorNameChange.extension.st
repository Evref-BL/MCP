Extension { #name : 'EpBehaviorNameChange' }

{ #category : '*MCP-IDE' }
EpBehaviorNameChange >> mcpRestoresNameAmong: someRenamedClasses [

	^ someRenamedClasses hasRestored: self
]
