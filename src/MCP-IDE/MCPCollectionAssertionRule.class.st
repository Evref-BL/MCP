"
Renraku rule that warns when a test asserts a collection message's answer where the asserter has a collection assertion for it.

A failed assert: says only that it failed. assertEmpty:, denyEmpty:, assertCollection:includesAll: and assertCollection:hasSameElements: print the collections they compared, so the failure says what the collection held. hasSameElements: counts occurrences, which comparing two Sets did not: a collection that repeats an element now fails.
"
Class {
	#name : 'MCPCollectionAssertionRule',
	#superclass : 'MCPMethodStyleRule',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'accessing' }
MCPCollectionAssertionRule class >> rationale [

	^ 'Assert a collection with the assertion made for it, such as assertEmpty: or assertCollection:hasSameElements:, which prints what the collection held when it fails, where assert: says only that it failed. hasSameElements: counts occurrences, which comparing two Sets did not.'
]

{ #category : 'accessing' }
MCPCollectionAssertionRule class >> ruleName [

	^ 'Use the collection assertions'
]

{ #category : 'initialization' }
MCPCollectionAssertionRule >> initialize [
	"deny: of isEmpty becomes denyEmpty: only where denyEmpty: asks nothing more of the collection than isEmpty."

	super initialize.
	self
		replace: '`@asserter `{ :node | MCPMethodStyleRule canSend: #assertEmpty: to: node } assert: `@collection isEmpty'
		with: '`@asserter assertEmpty: `@collection';
		replace: '`@asserter `{ :node | MCPMethodStyleRule canSend: #assertEmpty: to: node } assert: `@collection size equals: 0'
		with: '`@asserter assertEmpty: `@collection';
		replace: '`@asserter `{ :node | MCPMethodStyleRule canSend: #assertEmpty: to: node } deny: `@collection isNotEmpty'
		with: '`@asserter assertEmpty: `@collection';
		replace: '`@asserter `{ :node | MCPMethodStyleRule canSend: #assertEmpty: to: node } deny: `@collection notEmpty'
		with: '`@asserter assertEmpty: `@collection';
		replace: '`@asserter `{ :node | MCPMethodStyleRule canSend: #denyEmpty: to: node } assert: `@collection isNotEmpty'
		with: '`@asserter denyEmpty: `@collection';
		replace: '`@asserter `{ :node | MCPMethodStyleRule canSend: #denyEmpty: to: node } assert: `@collection notEmpty'
		with: '`@asserter denyEmpty: `@collection';
		replace:
			'`@asserter `{ :node | MCPMethodStyleRule canSend: #assertCollection:includesAll: to: node } assert: (`@collection includesAll: `@elements)'
		with: '`@asserter assertCollection: `@collection includesAll: `@elements';
		replace:
			'`@asserter `{ :node | MCPMethodStyleRule canSend: #assertCollection:includesAny: to: node } assert: (`@collection includesAny: `@elements)'
		with: '`@asserter assertCollection: `@collection includesAny: `@elements';
		replace:
			'`@asserter `{ :node | MCPMethodStyleRule canSend: #denyCollection:includesAll: to: node } deny: (`@collection includesAll: `@elements)'
		with: '`@asserter denyCollection: `@collection includesAll: `@elements';
		replace:
			'`@asserter `{ :node | MCPMethodStyleRule canSend: #denyCollection:includesAny: to: node } deny: (`@collection includesAny: `@elements)'
		with: '`@asserter denyCollection: `@collection includesAny: `@elements';
		replace:
			'`@asserter `{ :node | MCPMethodStyleRule canSend: #assertCollection:hasSameElements: to: node } assert: `@actual asSet equals: `@expected asSet'
		with: '`@asserter assertCollection: `@actual hasSameElements: `@expected'.
	self class denyEmptyAsksOnlyIsEmpty ifTrue: [
			self
				replace: '`@asserter `{ :node | MCPMethodStyleRule canSend: #denyEmpty: to: node } deny: `@collection isEmpty'
				with: '`@asserter denyEmpty: `@collection' ]
]
