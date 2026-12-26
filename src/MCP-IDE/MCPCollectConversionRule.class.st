"
I suggest collect:as: and flatCollect:as: when the receiver preserves the sequence of results.

For example, (#(1 2) collect: #odd) asOrderedCollection can build an OrderedCollection directly. For a Set of #bad -> 1 and #bad -> 2, (found collect: #key) asArray answers #(bad). Collecting directly into an Array answers #(bad bad). A Bag keeps both occurrences but can group them in a different order.
"
Class {
	#name : 'MCPCollectConversionRule',
	#superclass : 'MCPMethodStyleRule',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'testing' }
MCPCollectConversionRule class >> canConvert: aNode to: aClass [
	"A cascade sends its other messages to the intermediate collection. The new class name must also resolve to the intended global here."

	aNode parent parent isCascaded ifTrue: [ ^ false ].
	(aNode scope lookupVar: aClass name) == aClass binding ifFalse: [ ^ false ].
	^ (aClass == Set or: [ aClass == Bag ])
		  ifTrue: [ self canHashDuringCollection: aNode ]
		  ifFalse: [ self preservesSequence: aNode ]
]

{ #category : 'testing' }
MCPCollectConversionRule class >> canHashDuringCollection: aNode [
	"A later evaluation can still mutate a previous result. Hashing it earlier can even change the number of entries."

	| block |
	(self preservesSequence: aNode) ifFalse: [ ^ false ].
	block := aNode parent arguments first.
	^ block isBlock and: [ block body statements isNotEmpty and: [ block body statements last isLiteralNode ] ]
]

{ #category : 'testing' }
MCPCollectConversionRule class >> isArray: aNode [
	"Only array syntax guarantees Array. Even self can be an instance of a subclass."

	^ aNode isDynamicArray or: [ aNode isLiteralNode and: [ aNode value class == Array ] ]
]

{ #category : 'testing' }
MCPCollectConversionRule class >> isIntegerArray: aNode [

	^ aNode isLiteralNode and: [ aNode value class == Array and: [ aNode value allSatisfy: [ :each | each isInteger ] ] ]
]

{ #category : 'testing' }
MCPCollectConversionRule class >> preservesSequence: aNode [
	"Both collect: and flatCollect: keep order and repetitions for these receivers."

	^ (self isArray: aNode) or: [
			  aNode isMessage and: [
				  (#( asOrderedCollection asSortedCollection ) includes: aNode selector) and: [ self isArray: aNode receiver ] ] ]
]

{ #category : 'accessing' }
MCPCollectConversionRule class >> rationale [

	^ 'Use collect:as: or flatCollect:as: only when skipping the intermediate collection preserves order and repetitions.'
]

{ #category : 'accessing' }
MCPCollectConversionRule class >> ruleName [

	^ 'Use collect:as: for the result species'
]

{ #category : 'initialization' }
MCPCollectConversionRule >> initialize [

	super initialize.
	self
		replace: '(`@collection `{ :node | MCPCollectConversionRule canConvert: node to: Array } collect: `@block) asArray'
		with: '`@collection collect: `@block as: Array';
		replace:
			'(`@collection `{ :node | MCPCollectConversionRule canConvert: node to: OrderedCollection } collect: `@block) asOrderedCollection'
		with: '`@collection collect: `@block as: OrderedCollection';
		replace: '(`@collection `{ :node | MCPCollectConversionRule canConvert: node to: Set } collect: `@block) asSet'
		with: '`@collection collect: `@block as: Set';
		replace: '(`@collection `{ :node | MCPCollectConversionRule canConvert: node to: Bag } collect: `@block) asBag'
		with: '`@collection collect: `@block as: Bag';
		replace: '(`@collection `{ :node | MCPCollectConversionRule canConvert: node to: Array } flatCollect: `@block) asArray'
		with: '`@collection flatCollect: `@block as: Array';
		replace:
			'(`@collection `{ :node | MCPCollectConversionRule canConvert: node to: OrderedCollection } flatCollect: `@block) asOrderedCollection'
		with: '`@collection flatCollect: `@block as: OrderedCollection'
]
