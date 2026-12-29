"
The hits one critique_run found, in the order its pages list them.

I say how many hits each rule has, once the run is complete.

critique_run keeps me with the run, and a later page is read from me instead of running every rule again. I answer only while the image is the one the rules read: any change to code outdates me, one made while the rules run included, and so does turning a rule on or off.

```
hits := MCPCritiqueHits new.
hits keepFor: criteria.
hits addAll: { entry }.
hits answers: criteria. ""true until code changes""
```
"
Class {
	#name : 'MCPCritiqueHits',
	#superclass : 'Object',
	#instVars : [
		'entries',
		'criteria',
		'enabledRules',
		'isOutdated'
	],
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'adding' }
MCPCritiqueHits >> addAll: someEntries [

	entries addAll: someEntries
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

{ #category : 'accessing' }
MCPCritiqueHits >> criteria [

	^ criteria
]

{ #category : 'private' }
MCPCritiqueHits >> currentlyEnabledRules [

	^ (ReRuleManager visibleRuleClasses select: [ :each | each enabled ]) asIdentitySet
]

{ #category : 'accessing' }
MCPCritiqueHits >> entries [

	^ entries asArray
]

{ #category : 'initialization' }
MCPCritiqueHits >> initialize [

	super initialize.
	entries := OrderedCollection new.
	isOutdated := false
]

{ #category : 'testing' }
MCPCritiqueHits >> isOutdated [

	^ isOutdated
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

{ #category : 'accessing' }
MCPCritiqueHits >> size [

	^ entries size
]
