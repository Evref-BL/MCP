"
Tests MCPFailureText: what it keeps of a long text, and that a short one stays as it is.
"
Class {
	#name : 'MCPFailureTextTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'tests' }
MCPFailureTextTest >> testALongTextKeepsItsBeginningAndItsEnd [

	| limit text |
	limit := MCPFailureText characterLimit.
	text := MCPFailureText cut: ('Index 5000 {1} of the array' format: { (String new: limit * 3 withAll: $x) }).
	self assert: (text beginsWith: 'Index 5000 xxx').
	self assert: (text endsWith: 'xxx of the array').
	self assert:
		(text includesSubstring: (' [cut: {1} characters left out] ' format: { (limit * 2 + 'Index 5000  of the array' size) }))
]

{ #category : 'tests' }
MCPFailureTextTest >> testATextWithinTheLimitStaysAsItIs [

	| text |
	text := String new: MCPFailureText characterLimit withAll: $x.
	self assert: (MCPFailureText cut: text) identicalTo: text
]
