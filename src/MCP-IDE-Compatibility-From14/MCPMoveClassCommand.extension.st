Extension { #name : 'MCPMoveClassCommand' }

{ #category : '*MCP-IDE-Compatibility-From14' }
MCPMoveClassCommand >> check [
	"From Pharo 14, a new package whose name begins with a lowercase letter is refused, in these words."

	((self packageOrganizer hasPackage: self packageName) or: [ self packageName first isUppercase ]) ifFalse: [
		Error signal: 'Package names should be uppercase' ].
	^ self currentClass
]
