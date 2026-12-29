"
One run of Renraku's rules over a scope, which can stop at any time and go on later from where it stopped.

I run each rule on each entity it checks: the methods, then the nodes of the methods, the classes and the packages. A step is one rule on one entity. What a step finds is added to my hits together with my new position, so that a step that is stopped by force is done again, and no hit is lost or found twice. The hits of a run that stopped many times are then those of a run that never did, in the same order.

I keep the rule I am at, because some rules remember what they saw. I keep no syntax tree when I am told to forget them, since trees take much memory and can be parsed again.

	run := MCPCritiqueRun ruleClasses: { ReUsesTrueRule } scope: aCritiqueScope runsOn: [ :rule :entity | true ] entry: [ :critique :rule :entity | critique ].
	[ run isComplete ] whileFalse: [ run step ].
	run entries
"
Class {
	#name : 'MCPCritiqueRun',
	#superclass : 'Object',
	#instVars : [
		'scope',
		'passes',
		'runsOn',
		'entryBlock',
		'hits',
		'passIndex',
		'rule',
		'entities',
		'position',
		'isComplete',
		'isCountable',
		'wasStopped',
		'stuckText'
	],
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'instance creation' }
MCPCritiqueRun class >> ruleClasses: ruleClasses scope: aCritiqueScope runsOn: runsOnBlock entry: entryBlock [
	"runsOnBlock says whether a rule runs on an entity. entryBlock makes the entry of a hit, from the critique, the rule and the entity."

	^ self new
		  setRuleClasses: ruleClasses
		  scope: aCritiqueScope
		  runsOn: runsOnBlock
		  entry: entryBlock
]

{ #category : 'private' }
MCPCritiqueRun >> addNodeHitsOn: aMethod to: found [
	"A node rule is asked whether it wants the method before its nodes are walked, which is what Renraku's own sweeps do. A rule that excludes a method, as ReDoNotSendSuperInitializeInClassSideRule excludes every instance-side initialize, would otherwise be reported here and by no other tool. The tree gets its nodes back after each critique, since the rules that follow walk it too."

	| tree |
	(rule shouldCheckMethod: aMethod) ifFalse: [ ^ self ].
	tree := scope treeOf: aMethod.
	tree nodesDo: [ :eachNode |
			rule
				check: eachNode
				forCritiquesDo: [ :critique |
				[ found add: (entryBlock value: critique value: rule value: aMethod) ] ensure: [ scope giveBackNodesOf: tree ] ] ]
]

{ #category : 'accessing' }
MCPCritiqueRun >> doneRuleCount [
	"How many rules have run on every entity."

	isComplete ifTrue: [ ^ self ruleCount ].
	passIndex = 0 ifTrue: [ ^ 0 ].
	^ ((passes first: passIndex) collect: [ :each | each key ] as: IdentitySet) size - 1
]

{ #category : 'private' }
MCPCritiqueRun >> entitiesOfKind: aSymbol [
	"The nodes a rule checks are those of the methods."

	aSymbol = #class ifTrue: [ ^ scope behaviors ].
	aSymbol = #package ifTrue: [ ^ scope packages ].
	^ scope methods
]

{ #category : 'accessing' }
MCPCritiqueRun >> entries [

	^ hits entries
]

{ #category : 'running' }
MCPCritiqueRun >> forgetTrees [

	scope ifNotNil: [ :critiqueScope | critiqueScope forgetTrees ]
]

{ #category : 'accessing' }
MCPCritiqueRun >> hits [

	^ hits
]

{ #category : 'private' }
MCPCritiqueRun >> hitsOn: anEntity [

	| found |
	(runsOn value: rule value: anEntity) ifFalse: [ ^ #(  ) ].
	found := OrderedCollection new.
	(passes at: passIndex) value = #node
		ifTrue: [ self addNodeHitsOn: anEntity to: found ]
		ifFalse: [
		rule check: anEntity forCritiquesDo: [ :critique | found add: (entryBlock value: critique value: rule value: anEntity) ] ].
	^ found
]

{ #category : 'initialization' }
MCPCritiqueRun >> initialize [

	super initialize.
	hits := MCPCritiqueHits new.
	passIndex := 0.
	isComplete := false.
	wasStopped := false
]

{ #category : 'testing' }
MCPCritiqueRun >> isComplete [
	"Whether every rule ran on every entity."

	^ isComplete
]

{ #category : 'testing' }
MCPCritiqueRun >> isCountable [
	"Whether the scope is small enough to run every rule before the first page."

	^ isCountable ifNil: [ isCountable := scope isCountable ]
]

{ #category : 'private' }
MCPCritiqueRun >> kindsCheckedBy: aRuleClass [

	^ Array streamContents: [ :stream |
			  aRuleClass checksMethod ifTrue: [ stream nextPut: #method ].
			  aRuleClass checksNode ifTrue: [ stream nextPut: #node ].
			  aRuleClass checksClass ifTrue: [ stream nextPut: #class ].
			  aRuleClass checksPackage ifTrue: [ stream nextPut: #package ] ]
]

{ #category : 'running' }
MCPCritiqueRun >> noteStopped [

	wasStopped := true
]

{ #category : 'running' }
MCPCritiqueRun >> noteStuck [
	"The step at my position was stopped by force. Say where, for the caller to leave that rule out."

	wasStopped := true.
	rule ifNil: [ ^ self ].
	stuckText := '{1} had not ended on {2}.' format: {
			             rule class name.
			             (entities at: position + 1 ifAbsent: [ 'its scope' ]) printString }
]

{ #category : 'accessing' }
MCPCritiqueRun >> progressText [
	"As in: 120 of 212 rules are done."

	^ '{1} of {2} rules are done.' format: {
			  self doneRuleCount.
			  self ruleCount }
]

{ #category : 'accessing' }
MCPCritiqueRun >> ruleCount [

	^ (passes collect: [ :each | each key ] as: IdentitySet) size
]

{ #category : 'initialization' }
MCPCritiqueRun >> setRuleClasses: ruleClasses scope: aCritiqueScope runsOn: runsOnBlock entry: aBlock [

	scope := aCritiqueScope.
	runsOn := runsOnBlock.
	entryBlock := aBlock.
	passes := Array streamContents: [ :stream |
		          ruleClasses do: [ :each | (self kindsCheckedBy: each) do: [ :kind | stream nextPut: each -> kind ] ] ]
]

{ #category : 'private' }
MCPCritiqueRun >> startNextPass [
	"A pass is one rule over one kind of entities. A complete run needs only its hits."

	| nextEntities nextRule pass |
	passIndex = passes size ifTrue: [
			isComplete := true.
			entities := rule := scope := nil.
			^ self ].
	pass := passes at: passIndex + 1.
	nextRule := pass key new.
	nextEntities := self entitiesOfKind: pass value.
	[
		rule := nextRule.
		entities := nextEntities.
		position := 0.
		passIndex := passIndex + 1 ] valueUnpreemptively
]

{ #category : 'running' }
MCPCritiqueRun >> step [
	"Run one rule on one entity. The position moves on together with the hits: a process stopped by force cannot be stopped between the two."

	| found |
	[ entities isNil or: [ position >= entities size ] ] whileTrue: [
			self startNextPass.
			isComplete ifTrue: [ ^ self ] ].
	found := self hitsOn: (entities at: position + 1).
	stuckText := nil.
	found ifEmpty: [ ^ position := position + 1 ].
	[
		position := position + 1.
		hits addAll: found ] valueUnpreemptively
]

{ #category : 'accessing' }
MCPCritiqueRun >> stuckText [
	"A sentence that names the rule that was stopped by force and the entity it was at, or nil."

	^ stuckText
]

{ #category : 'testing' }
MCPCritiqueRun >> wasStopped [
	"Whether a call ended while the rules it needed were still running."

	^ wasStopped
]
