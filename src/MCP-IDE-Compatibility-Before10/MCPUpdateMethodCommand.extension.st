Extension { #name : 'MCPUpdateMethodCommand' }

{ #category : '*MCP-IDE-Compatibility-Before10' }
MCPUpdateMethodCommand >> removalOf: anArgumentName from: aSelector leaving: aSelectorLeft [
	"Pharo 9's refactoring cannot be told the selector it leaves; MCPRemoveParameterRefactoring can."

	^ (MCPRemoveParameterRefactoring
		   model: self refactoringModel
		   removeParameter: anArgumentName
		   in: behavior
		   selector: aSelector)
		  newSelector: aSelectorLeft;
		  yourself
]
