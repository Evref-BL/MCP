"
I fuse a filter and a mapping only when they can run interleaved. For example, (#(1 2) select: #odd) collect: [ :e | e squared ] can use select:thenCollect:. With two blocks that log their calls the log would change.
"
Class {
	#name : 'MCPFilterThenCollectRule',
	#superclass : 'MCPMethodStyleRule',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'testing' }
MCPFilterThenCollectRule class >> canInterleave: aNode [
	"The second argument would be evaluated earlier. Require a block literal and a first pass that cannot depend on the second."

	| firstPass |
	firstPass := aNode parent.
	aNode parent parent isCascaded ifTrue: [ ^ false ].
	firstPass parent arguments first isBlock ifFalse: [ ^ false ].
	^ (MCPCollectConversionRule isIntegerArray: aNode) and: [ self isSimpleTest: firstPass arguments first ]
]

{ #category : 'testing' }
MCPFilterThenCollectRule class >> isSimpleTest: aNode [
	"On literal integers these predicates have no side effects and cannot fail."

	| expression |
	aNode isLiteralNode ifTrue: [ ^ #( odd even positive negative isZero ) includes: aNode value ].
	(aNode isBlock and: [ aNode arguments size = 1 and: [ aNode body statements size = 1 ] ]) ifFalse: [ ^ false ].
	expression := aNode body statements first.
	^ expression isMessage and: [
		  expression receiver = aNode arguments first and: [ #( odd even positive negative isZero ) includes: expression selector ] ]
]

{ #category : 'accessing' }
MCPFilterThenCollectRule class >> rationale [

	^ 'Use select:thenCollect: or reject:thenCollect: when interleaving the blocks preserves their effects.'
]

{ #category : 'accessing' }
MCPFilterThenCollectRule class >> ruleName [

	^ 'Use fused filter and collect'
]

{ #category : 'initialization' }
MCPFilterThenCollectRule >> initialize [

	super initialize.
	self
		replace:
			'(`@collection `{ :node | MCPFilterThenCollectRule canInterleave: node } select: `@filterBlock) collect: `@collectBlock'
		with: '`@collection select: `@filterBlock thenCollect: `@collectBlock';
		replace:
			'(`@collection `{ :node | MCPFilterThenCollectRule canInterleave: node } reject: `@filterBlock) collect: `@collectBlock'
		with: '`@collection reject: `@filterBlock thenCollect: `@collectBlock'
]
