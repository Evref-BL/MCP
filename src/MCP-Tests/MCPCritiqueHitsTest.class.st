"
Tests that the hits a critique run kept answer a later page only while the rules would find them again, and that they count each rule's hits.

For example, `testAnswersNoOtherCriteria` keeps the hits of one scope and asks them for another.
"
Class {
	#name : 'MCPCritiqueHitsTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'private' }
MCPCritiqueHitsTest >> hitsOfRules: ruleClassNames [

	| hits |
	hits := MCPCritiqueHits new.
	ruleClassNames do: [ :each | hits add: { (#ruleClass -> each) } asDictionary ].
	^ hits
]

{ #category : 'tests' }
MCPCritiqueHitsTest >> testAChangeToCodeOutdatesTheHits [

	| hits |
	hits := MCPCritiqueHits new.
	hits keepFor: #zoo.
	SystemAnnouncer uniqueInstance announce: (MethodAdded method: self class >> testSelector).
	self deny: (hits answers: #zoo)
]

{ #category : 'tests' }
MCPCritiqueHitsTest >> testAnswersNoOtherCriteria [

	| hits |
	hits := MCPCritiqueHits new.
	self deny: (hits answers: #zoo).
	hits keepFor: #zoo.
	self assert: (hits answers: #zoo).
	self deny: (hits answers: #farm)
]

{ #category : 'tests' }
MCPCritiqueHitsTest >> testCountsTheHitsOfEachRule [

	| counts |
	counts := (self hitsOfRules: #( 'ZooRule' 'FarmRule' 'ZooRule' )) countsByRule.
	self assert: counts size equals: 2.
	self assert: (counts at: 'ZooRule') equals: 2.
	self assert: (counts at: 'FarmRule') equals: 1
]

{ #category : 'tests' }
MCPCritiqueHitsTest >> testHoldsEveryHitUnlessStoppedAtItsMaximum [

	| hits |
	hits := self hitsOfRules: #( 'ZooRule' 'FarmRule' ).
	self assert: hits holdsEveryHit.
	hits stopAt: 3.
	self assert: hits holdsEveryHit.
	hits stopAt: 2.
	self deny: hits holdsEveryHit
]

{ #category : 'tests' }
MCPCritiqueHitsTest >> testTurningARuleOffOutdatesTheHits [

	| enabled hits |
	enabled := MCPStringConcatenationRule enabled.
	hits := MCPCritiqueHits new.
	hits keepFor: #zoo.
	[
		MCPStringConcatenationRule enabled: enabled not.
		self deny: (hits answers: #zoo) ] ensure: [ MCPStringConcatenationRule enabled: enabled ].
	self assert: (hits answers: #zoo)
]
