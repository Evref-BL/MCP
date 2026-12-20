"
Removes an argument as Pharo 9's refactoring does, but leaves the selector newSelector: names, as Pharo 10's refactoring does. Without newSelector:, it leaves the selector Pharo 9 computes, the old one without the argument's keyword.
"
Class {
	#name : 'MCPRemoveParameterRefactoring',
	#superclass : 'RBRemoveParameterRefactoring',
	#category : 'MCP-IDE-Compatibility-Before10',
	#package : 'MCP-IDE-Compatibility-Before10'
}

{ #category : 'transforming' }
MCPRemoveParameterRefactoring >> computeNewSelector [
	"The selector given with newSelector:, else the one Pharo 9 computes. Pharo 9's computation is run either way, for the failures it signals."

	| computed |
	computed := super computeNewSelector.
	^ newSelector ifNil: [ computed ]
]

{ #category : 'accessing' }
MCPRemoveParameterRefactoring >> newSelector: aSelector [
	"The selector the removal leaves, as Pharo 10's newSelector: sets it."

	newSelector := aSelector
]
