"
I suggest sorted for an Array of integers. For example, #(2 1) asSortedCollection asArray answers #(1 2). On an OrderedCollection, sorted would return an OrderedCollection. A custom comparison can also observe a different order of calls.
"
Class {
	#name : 'MCPSortedCollectionConversionRule',
	#superclass : 'MCPMethodStyleRule',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'accessing' }
MCPSortedCollectionConversionRule class >> rationale [

	^ 'Use sorted for an Array when changing the order of comparisons has no effect.'
]

{ #category : 'accessing' }
MCPSortedCollectionConversionRule class >> ruleName [

	^ 'Avoid sorted collection conversion chains'
]

{ #category : 'initialization' }
MCPSortedCollectionConversionRule >> initialize [

	super initialize.
	self
		replace: '`@collection `{ :node | MCPCollectConversionRule isIntegerArray: node } asSortedCollection asArray'
		with: '`@collection sorted';
		replace:
			'(`@collection `{ :node | MCPCollectConversionRule isIntegerArray: node } asSortedCollection: [ :`a :`b | `a <= `b ]) asArray'
		with: '`@collection sorted: [ :`a :`b | `a <= `b ]';
		replace:
			'(`@collection `{ :node | MCPCollectConversionRule isIntegerArray: node } asSortedCollection: [ :`a :`b | `a >= `b ]) asArray'
		with: '`@collection sorted: [ :`a :`b | `a >= `b ]'
]
