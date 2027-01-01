"
Tests MCPRewrittenSenders: which methods it takes for ones Pharo rewrote by itself, and when it drops one.
"
Class {
	#name : 'MCPRewrittenSendersTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests-Utilities',
	#package : 'MCP-Tests',
	#tag : 'Utilities'
}

{ #category : 'tests' }
MCPRewrittenSendersTest >> testAMethodOfARemovedClassIsNotTakenForOneOfALaterClassOfThatName [
	"A method finds its class by name, so one of a removed class answers a later class of the same name."

	self withRewrittenSenderDo: [ :class |
			| laterClass rewrittenSource |
			rewrittenSource := (class >> #sender) sourceCode.
			self removeClassNamed: class name.
			laterClass := self
				              createClassNamed: 'MCPRewrittenSenderFixture'
				              superclassName: 'Object'
				              slots: #(  )
				              classSlots: #(  ).
			self ensureMethodSource: rewrittenSource protocol: 'tests' on: laterClass.
			self deny: (MCPRewrittenSenders rewrittenMethods anySatisfy: [ :each | each methodClass == laterClass ]) ]
]

{ #category : 'tests' }
MCPRewrittenSendersTest >> testAMethodPharoRewroteIsKnownAfterItsClassGetsASlot [
	"Pharo then compiles each method of the class again, from the same source."

	self withRewrittenSenderDo: [ :class |
			self callToolNamed: 'class_update' withArguments: {
					(#name -> class name).
					(#slots -> { (#add -> #( 'extra' )) } asDictionary) } asDictionary.
			self assert: class slotNames equals: #( #extra ).
			self
				assert: (MCPRewrittenSenders rewrittenMethods select: [ :each | each methodClass == class ] thenCollect: [ :each | each printString ])
				equals: { (class >> #sender) printString } ]
]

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

{ #category : 'tests' }
MCPRewrittenSendersTest >> testAMethodSomebodyGivesTheSameSourceAgainIsNotTakenForOnePharoRewrote [

	self withRewrittenSenderDo: [ :class |
			| rewrittenSource |
			rewrittenSource := (class >> #sender) sourceCode.
			self ensureMethodSource: self senderOfDeprecatedNameSource protocol: 'tests' on: class.
			self ensureMethodSource: rewrittenSource protocol: 'tests' on: class.
			self deny: (MCPRewrittenSenders rewrittenMethods anySatisfy: [ :each | each methodClass == class ]) ]
]

{ #category : 'tests' }
MCPRewrittenSendersTest >> testAMethodSomebodyRemovedIsNotTakenForOnePharoRewrote [

	self withRewrittenSenderDo: [ :class |
			| rewrittenSource |
			rewrittenSource := (class >> #sender) sourceCode.
			class removeSelector: #sender.
			self ensureMethodSource: rewrittenSource protocol: 'tests' on: class.
			self deny: (MCPRewrittenSenders rewrittenMethods anySatisfy: [ :each | each methodClass == class ]) ]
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
