"
Renraku rule that warns when a test expects any Error or Exception to be signaled.

should:raise: Error passes on any error, a MessageNotUnderstood included, so a block that fails for another reason passes the test. The test should expect the class the code signals or, for a plain Error, check what the exception says. Only the test's author knows which, so the rule rewrites nothing.
"
Class {
	#name : 'MCPSpecificExceptionRule',
	#superclass : 'ReNodeMatchRule',
	#traits : 'TMCPAgentRule',
	#classTraits : 'TMCPAgentRule classTrait',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'testing' }
MCPSpecificExceptionRule class >> isAnyError: aNode [
	"Whether aNode names Error or Exception, which every error is an instance of."

	^ aNode isVariable and: [ #( #Error #Exception ) includes: aNode name asSymbol ]
]

{ #category : 'accessing' }
MCPSpecificExceptionRule class >> rationale [

	^ 'should:raise: Error passes on any error, a MessageNotUnderstood included, so a test whose block fails for another reason passes. Expect the class the code signals or, for a plain Error, check what it says with should:raise:whoseDescriptionIncludes:description: or should:raise:withExceptionDo:.'
]

{ #category : 'accessing' }
MCPSpecificExceptionRule class >> ruleName [

	^ 'Expect the exception class the code signals, or check what a plain Error says'
]

{ #category : 'running' }
MCPSpecificExceptionRule >> agentCheck: aNode forCritiquesDo: aCriticBlock [

	super check: aNode forCritiquesDo: aCriticBlock
]

{ #category : 'initialization' }
MCPSpecificExceptionRule >> initialize [

	super initialize.
	self matchesAny: #( '`@asserter should: `@block raise: `{ :node | MCPSpecificExceptionRule isAnyError: node }'
		   '`@asserter should: `@block raise: `{ :node | MCPSpecificExceptionRule isAnyError: node } description: `@description' )
]
