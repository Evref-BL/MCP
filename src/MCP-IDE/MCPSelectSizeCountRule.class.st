"
I replace a selection with count: when the collection counts every matching element. For example, (#(1 1 2) select: #odd) size and (#(1 1 2) count: #odd) both answer 2.
"
Class {
	#name : 'MCPSelectSizeCountRule',
	#superclass : 'MCPMethodStyleRule',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'testing' }
MCPSelectSizeCountRule class >> canCount: aNode [
	"A custom select: need not agree with count: or even implement it."

	aNode parent parent isCascaded ifTrue: [ ^ false ].
	^ (MCPCollectConversionRule preservesSequence: aNode) or: [
			  aNode isMessage and: [
				  (#( asSet asBag ) includes: aNode selector) and: [ MCPCollectConversionRule isIntegerArray: aNode receiver ] ] ]
]

{ #category : 'accessing' }
MCPSelectSizeCountRule class >> rationale [

	^ 'Use count: when it counts the same elements as select: followed by size.'
]

{ #category : 'accessing' }
MCPSelectSizeCountRule class >> ruleName [

	^ 'Use count: instead of select: size'
]

{ #category : 'initialization' }
MCPSelectSizeCountRule >> initialize [

	super initialize.
	self
		replace: '(`@collection `{ :node | MCPSelectSizeCountRule canCount: node } select: `@block) size'
		with: '`@collection count: `@block'
]
