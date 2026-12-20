Extension { #name : 'MCPUpdateMethodCommand' }

{ #category : '*MCP-IDE-Compatibility-From10' }
MCPUpdateMethodCommand >> removalOf: anArgumentName from: aSelector leaving: aSelectorLeft [

	^ (RBRemoveParameterRefactoring
		   model: self refactoringModel
		   removeParameter: anArgumentName
		   in: behavior
		   selector: aSelector)
		  newSelector: aSelectorLeft;
		  yourself
]
