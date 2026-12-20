"
Renraku rule that warns when MCP-authored methods catch MessageNotUnderstood as normal control flow.

MessageNotUnderstood should model an actual exceptional send failure, not be used as a substitute for collaborator contracts, typed boundary adapters, or explicit MCP compatibility messages. When an external object has optional protocol, add a small dispatch point such as an mcp-prefixed extension method and let ordinary message dispatch express the variation.
"
Class {
	#name : 'MCPMessageNotUnderstoodHandlerRule',
	#superclass : 'ReAbstractRule',
	#traits : 'TMCPAgentRule',
	#classTraits : 'TMCPAgentRule classTrait',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'testing - interest' }
MCPMessageNotUnderstoodHandlerRule class >> checksMethod [

	^ true
]

{ #category : 'accessing' }
MCPMessageNotUnderstoodHandlerRule class >> forbiddenExceptionName [

	^ #MessageNotUnderstood
]

{ #category : 'accessing' }
MCPMessageNotUnderstoodHandlerRule class >> rationale [

	^ 'A MessageNotUnderstood handler also catches the errors of real bugs anywhere in the code its block runs, and hides them. Keep it for tools such as debuggers.'
]

{ #category : 'accessing' }
MCPMessageNotUnderstoodHandlerRule class >> ruleName [

	^ 'Avoid MessageNotUnderstood handlers'
]

{ #category : 'running' }
MCPMessageNotUnderstoodHandlerRule >> agentCheck: aMethod forCritiquesDo: aCriticBlock [

	aMethod sendNodes do: [ :sendNode |
			(self isMessageNotUnderstoodHandlerSend: sendNode) ifTrue: [
					aCriticBlock cull: (self
							 createTrivialCritiqueOn: aMethod
							 intervalOf: sendNode
							 hint: 'Use explicit dispatch or a compatibility method instead of catching MessageNotUnderstood.') ] ]
]

{ #category : 'private' }
MCPMessageNotUnderstoodHandlerRule >> isMessageNotUnderstoodHandlerSend: sendNode [

	| exceptionNode |
	sendNode selector = #on:do: ifFalse: [ ^ false ].
	exceptionNode := sendNode arguments first.
	^ exceptionNode isVariable and: [ exceptionNode name = self class forbiddenExceptionName ]
]
