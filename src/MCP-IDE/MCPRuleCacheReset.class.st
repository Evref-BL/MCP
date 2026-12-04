"
Renraku keeps one instance of each rule for each package, and makes them again when a rule class is added or removed, but not when a rule's method changes. A rule that builds its matching when it is made, as a rewrite rule does in initialize, would go on matching what it used to, and a method's critiques would disagree with critique_run, which makes its rules afresh. This drops the kept rules when a method of a rule changes, by whatever means.
"
Class {
	#name : 'MCPRuleCacheReset',
	#superclass : 'Object',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'class initialization' }
MCPRuleCacheReset class >> initialize [

	self subscribe
]

{ #category : 'event handling' }
MCPRuleCacheReset class >> methodChanged: aMethodAnnouncement [

	(aMethodAnnouncement classAffected instanceSide inheritsFrom: ReAbstractRule) ifTrue: [ ReRuleManager reset ]
]

{ #category : 'class initialization' }
MCPRuleCacheReset class >> subscribe [

	SystemAnnouncer uniqueInstance unsubscribe: self.
	SystemAnnouncer uniqueInstance weak
		when: MethodAdded send: #methodChanged: to: self;
		when: MethodModified send: #methodChanged: to: self;
		when: MethodRemoved send: #methodChanged: to: self
]
