"
Renraku rule that warns when MCP-authored production methods use respondsTo:.

In ordinary Smalltalk code, collaborators and internal APIs should be modeled directly instead of guarded reflectively. Version drift belongs in PharoBackwardCompatibility, and external APIs should prefer testing protocol or explicit capability messages before falling back to reflective selector probes.
"
Class {
	#name : 'MCPRespondsToUsageRule',
	#superclass : 'ReAbstractRule',
	#traits : 'TMCPAgentRule',
	#classTraits : 'TMCPAgentRule classTrait',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'testing - interest' }
MCPRespondsToUsageRule class >> checksMethod [

	^ true
]

{ #category : 'accessing' }
MCPRespondsToUsageRule class >> forbiddenSelector [

	^ #respondsTo:
]

{ #category : 'accessing' }
MCPRespondsToUsageRule class >> rationale [

	^ 'respondsTo: decides by what a class implements, not by what the object is for, so a proxy, or a method renamed or moved elsewhere, silently changes which path runs. Keep it for tools that inspect code.'
]

{ #category : 'accessing' }
MCPRespondsToUsageRule class >> ruleName [

	^ 'Avoid respondsTo:'
]

{ #category : 'running' }
MCPRespondsToUsageRule >> agentCheck: aMethod forCritiquesDo: aCriticBlock [

	aMethod sendNodes do: [ :sendNode |
			sendNode selector = self class forbiddenSelector ifTrue: [
					aCriticBlock cull: (self
							 createTrivialCritiqueOn: aMethod
							 intervalOf: sendNode
							 hint:
							 'Use collaborator contracts or testing protocol first, and a compatibility method for a difference between Pharo versions.') ] ]
]
