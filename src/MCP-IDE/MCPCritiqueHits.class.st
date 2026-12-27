"
The hits one critique_run found, in the order its pages list them.

A run over a scope small enough to count goes to its end, so I say how many hits each rule has. critique_run then keeps me, and a later page is read from me instead of running every rule again. A run over more than that, such as the whole image, stops at a maximum, and I know no count.

I answer later pages only while the image is the one the rules read: any change to code outdates me, one made while the rules run included, and so does turning a rule on or off.

```
hits := MCPCritiqueHits new stopAt: 21.
hits keepFor: criteria.
hits add: entry.
hits isFull. ""false, so the run goes on""
hits answers: criteria. ""true until code changes""
```
"
Class {
	#name : 'MCPCritiqueHits',
	#superclass : 'Object',
	#instVars : [
		'entries',
		'maximum',
		'criteria',
		'enabledRules',
		'isOutdated'
	],
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'adding' }
MCPCritiqueHits >> add: anEntry [

	entries add: anEntry
]

{ #category : 'keeping' }
MCPCritiqueHits >> answers: aCriteria [
	"Whether running the rules as aCriteria says would find these hits again. Turning a rule on or off announces nothing, so the rules that are on are compared."

	^ isOutdated not and: [ criteria = aCriteria and: [ enabledRules = self currentlyEnabledRules ] ]
]

{ #category : 'accessing' }
MCPCritiqueHits >> countsByRule [
	"How many hits each rule has, under the name of its class."

	^ (entries collect: [ :each | each at: #ruleClass ] as: Bag) valuesAndCounts
]

{ #category : 'private' }
MCPCritiqueHits >> currentlyEnabledRules [

	^ (ReRuleManager visibleRuleClasses select: [ :each | each enabled ]) asIdentitySet
]

{ #category : 'accessing' }
MCPCritiqueHits >> entries [

	^ entries asArray
]

{ #category : 'testing' }
MCPCritiqueHits >> holdsEveryHit [
	"Whether the run went to its end, so that the hits can be counted."

	^ self isFull not
]

{ #category : 'initialization' }
MCPCritiqueHits >> initialize [

	super initialize.
	entries := OrderedCollection new.
	isOutdated := false
]

{ #category : 'testing' }
MCPCritiqueHits >> isFull [

	^ maximum isNotNil and: [ entries size >= maximum ]
]

{ #category : 'keeping' }
MCPCritiqueHits >> keepFor: aCriteria [
	"Answer later pages of the run aCriteria describes, until the image changes. Sent before the rules run, since code can change while they do."

	criteria := aCriteria.
	enabledRules := self currentlyEnabledRules.
	SystemAnnouncer uniqueInstance weak when: SystemAnnouncement send: #outdate to: self
]

{ #category : 'keeping' }
MCPCritiqueHits >> outdate [

	isOutdated := true.
	SystemAnnouncer uniqueInstance unsubscribe: self
]

{ #category : 'configuring' }
MCPCritiqueHits >> stopAt: aNumber [
	"The run ends once it has found this many, whatever is left to run."

	maximum := aNumber
]
