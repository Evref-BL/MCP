"
Tests that the hits a critique run kept answer a later page only while the rules would find them again, and that they count each rule's hits.

For example, `testAnswersNoOtherCriteria` keeps the hits of one scope and asks them for another.
"
Class {
	#name : 'MCPCritiqueHitsTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Critiques',
	#package : 'MCP-Tests',
	#tag : 'Critiques'
}

{ #category : 'private' }
MCPCritiqueHitsTest >> hitsOfRules: ruleClassNames [

	^ MCPCritiqueHits new
		  addAll: (ruleClassNames collect: [ :each | { (#ruleClass -> each) } asDictionary ]);
		  yourself
]

{ #category : 'tests' }
MCPCritiqueHitsTest >> testAChangeToCodeOutdatesTheHits [

	| class hits |
	class := self
		         createClassNamed: 'MCPCritiqueHitsTestTarget'
		         superclassName: 'Object'
		         slots: #(  )
		         classSlots: #(  ).
	[
		hits := MCPCritiqueHits new.
		hits keepFor: #zoo.
		class compile: 'answer ^ 42' classified: 'accessing'.
		self deny: (hits answers: #zoo) ] ensure: [ self removeClassNamed: 'MCPCritiqueHitsTestTarget' ]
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
