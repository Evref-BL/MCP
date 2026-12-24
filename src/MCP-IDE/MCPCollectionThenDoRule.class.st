"
I suggest one traversal when the first pass can run interleaved with the second and the result of do: is unused. For example, (#(1 2) select: #odd) do: [ :e | log add: e ] can use select:thenDo:. A return of the same expression needs the filtered collection.
"
Class {
	#name : 'MCPCollectionThenDoRule',
	#superclass : 'MCPMethodStyleRule',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'accessing' }
MCPCollectionThenDoRule class >> rationale [

	^ 'Use thenDo: only when the blocks can run interleaved and the result is unused.'
]

{ #category : 'accessing' }
MCPCollectionThenDoRule class >> ruleName [

	^ 'Use fused collection iteration'
]

{ #category : 'initialization' }
MCPCollectionThenDoRule >> initialize [

	super initialize.
	self
		replace:
			'(`@collection `{ :node | (MCPMethodStyleRule isValueUnused: node parent parent) and: [ MCPFilterThenCollectRule canInterleave: node ] } collect: `@collectBlock) do: `@doBlock'
		with: '`@collection collect: `@collectBlock thenDo: `@doBlock';
		replace:
			'(`@collection `{ :node | (MCPMethodStyleRule isValueUnused: node parent parent) and: [ MCPFilterThenCollectRule canInterleave: node ] } select: `@filterBlock) do: `@doBlock'
		with: '`@collection select: `@filterBlock thenDo: `@doBlock';
		replace:
			'(`@collection `{ :node | (MCPMethodStyleRule isValueUnused: node parent parent) and: [ MCPFilterThenCollectRule canInterleave: node ] } reject: `@filterBlock) do: `@doBlock'
		with: '`@collection reject: `@filterBlock thenDo: `@doBlock'
]
