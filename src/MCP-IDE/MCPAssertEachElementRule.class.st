"
Renraku rule that warns when a test asserts a condition of every element through allSatisfy:, anySatisfy: or noneSatisfy:.

A quantified assertion fails without saying which element broke it. Asserting the condition of each element in a do: fails on that element, with the element at hand in the debugger.

Only a block of one statement is rewritten, and only where nothing reads the assertion's answer, since do: answers the collection. The asserter must be a variable: the rewrite sends to it once per element.
"
Class {
	#name : 'MCPAssertEachElementRule',
	#superclass : 'MCPMethodStyleRule',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'accessing' }
MCPAssertEachElementRule class >> rationale [

	^ 'Assert the condition of each element in a do: instead of asserting allSatisfy:, anySatisfy: or noneSatisfy: of the whole, which fails without saying which element broke it.'
]

{ #category : 'accessing' }
MCPAssertEachElementRule class >> ruleName [

	^ 'Assert each element'
]

{ #category : 'initialization' }
MCPAssertEachElementRule >> initialize [

	super initialize.
	self
		replace:
			'`asserter `{ :node | MCPMethodStyleRule isValueUnused: node parent } assert: (`@collection allSatisfy: [ :`each | `@condition ])'
		with: '`@collection do: [ :`each | `asserter assert: `@condition ]';
		replace:
			'`asserter `{ :node | MCPMethodStyleRule isValueUnused: node parent } assert: (`@collection noneSatisfy: [ :`each | `@condition ])'
		with: '`@collection do: [ :`each | `asserter deny: `@condition ]';
		replace:
			'`asserter `{ :node | MCPMethodStyleRule isValueUnused: node parent } deny: (`@collection anySatisfy: [ :`each | `@condition ])'
		with: '`@collection do: [ :`each | `asserter deny: `@condition ]'
]
