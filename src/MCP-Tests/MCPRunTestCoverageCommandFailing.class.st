"
I am a coverage command whose run of the tests fails, to check that the instrumentation of the methods is removed after an error.
"
Class {
	#name : 'MCPRunTestCoverageCommandFailing',
	#superclass : 'MCPRunTestCoverageCommand',
	#category : 'MCP-Tests-Support',
	#package : 'MCP-Tests',
	#tag : 'Support'
}

{ #category : 'private' }
MCPRunTestCoverageCommandFailing >> runEachSelectionUntil: deadline [

	self error: 'Coverage runner fixture failure'
]
