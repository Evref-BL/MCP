"
Tests MCPRewrittenSenders: which methods it takes for ones Pharo rewrote by itself, and when it drops one.
"
Class {
	#name : 'MCPRewrittenSendersTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'tests' }
MCPRewrittenSendersTest >> testAMethodPharoRewroteIsKnownUntilItChangesAgain [

	self withRewrittenSenderDo: [ :class |
			self assertCollection: MCPRewrittenSenders rewrittenMethods includesAll: { (class >> #sender) }.
			self ensureMethodSource: self senderOfDeprecatedNameSource protocol: 'tests' on: class.
			self deny: (MCPRewrittenSenders rewrittenMethods anySatisfy: [ :each | each methodClass == class ]) ]
]

{ #category : 'tests' }
MCPRewrittenSendersTest >> testAMethodSomebodyChangesIsNotTakenForOnePharoRewrote [

	self withRewrittenSenderDo: [ :class |
			self ensureMethodSource: 'newName ^ 43' protocol: 'tests' on: class.
			self
				assert: (MCPRewrittenSenders rewrittenMethods select: [ :each | each methodClass == class ] thenCollect: [ :each | each selector ])
				equals: #( #sender ) ]
]

{ #category : 'private' }
MCPRewrittenSendersTest >> withRewrittenSenderDo: aBlock [
	"aBlock takes a class whose method sender Pharo has rewritten."

	| class |
	class := self
		         createClassNamed: 'MCPRewrittenSenderFixture'
		         superclassName: 'Object'
		         slots: #(  )
		         classSlots: #(  ).
	[
		self ensureDeprecatedNameFixtureIn: class.
		self withSenderRewritingDuring: [
				[ class new perform: #sender ]
					on: Deprecation
					do: [ :deprecation | deprecation resume: deprecation defaultAction ] ].
		aBlock value: class ] ensure: [ self removeClassNamed: 'MCPRewrittenSenderFixture' ]
]
