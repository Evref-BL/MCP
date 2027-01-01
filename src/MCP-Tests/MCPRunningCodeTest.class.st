"
What a call does when it loads another version of the code it runs: it ends in the methods it began in.
"
Class {
	#name : 'MCPRunningCodeTest',
	#superclass : 'MCPRepositoryHeadTest',
	#category : 'MCP-Tests-Server',
	#package : 'MCP-Tests',
	#tag : 'Server'
}

{ #category : 'tests' }
MCPRunningCodeTest >> testACallEndsInTheCodeItBeganIn [
	"The files do not define what the call sends once it has loaded them, as when they hold another version of the tool that loads them. The method that was there may send another that is gone too."

	self withCheckoutDo: [ :repositoryName :location |
			| alpha request result tool |
			self compile: 'imageOnly' answering: 'self alsoImageOnly + 1' in: 'MCPLineEndsAlpha'.
			self compile: 'alsoImageOnly' answering: '41' in: 'MCPLineEndsAlpha'.
			alpha := (self classNamed: 'MCPLineEndsAlpha') new.
			tool := MCPToolReloadRepository new.
			request := MCPToolRequest tool: tool arguments: { (#repository -> repositoryName) } asDictionary.
			result := tool
				          executeOperationFor: request
				          work: [ (MCPReloadRepositoryCommand repository: (tool repositoryFor: request)) execute ]
				          successResult: [ :warnings |
				          tool successResultText: alpha imageOnly printString data: Dictionary new warnings: warnings ].
			self assert: (result structuredContent at: #summary) equals: '42'.
			self deny: (alpha class includesSelector: #imageOnly) ]
]

{ #category : 'tests' }
MCPRunningCodeTest >> testAMessageMCPNeverUnderstoodFails [

	self
		should: [ MCPRunningCode new evaluator value: [ Object new perform: #mcpNeverUnderstood ] ]
		raise: MessageNotUnderstood
		withExceptionDo: [ :error | self assert: error message selector equals: #mcpNeverUnderstood ]
]

{ #category : 'tests' }
MCPRunningCodeTest >> testAMethodOfARemovedClassStillAnswers [
	"The version loaded may lack a class whose instance the call holds."

	self createClassNamed: 'MCPRunningCodeRemovedProbe' inPackageNamed: 'MCPRunningCodeRemoved'.
	[
		| evaluator probe |
		self compile: 'one' answering: '1' in: 'MCPRunningCodeRemovedProbe'.
		probe := (self classNamed: 'MCPRunningCodeRemovedProbe') new.
		evaluator := MCPRunningCode new evaluator.
		self removePackageNamed: 'MCPRunningCodeRemoved'.
		self assert: (evaluator value: [ probe one ]) equals: 1 ] ensure: [ self removePackageNamed: 'MCPRunningCodeRemoved' ]
]
