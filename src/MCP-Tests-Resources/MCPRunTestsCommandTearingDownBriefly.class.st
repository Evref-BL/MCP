"
A test-running command that gives the test a timeout interrupts, a test resource and a call to a library less time than the command does, so that a test of those limits answers sooner.
"
Class {
	#name : 'MCPRunTestsCommandTearingDownBriefly',
	#superclass : 'MCPRunTestsCommand',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'private - timeout' }
MCPRunTestsCommandTearingDownBriefly >> interruptedTearDownTimeLimit [
	"Long enough for a stopped test to reach its call to a library on a slow machine, and shorter than libraryCallTimeLimit, so that this limit runs out in the call."

	^ 500 milliSeconds
]

{ #category : 'private - held' }
MCPRunTestsCommandTearingDownBriefly >> libraryCallTimeLimit [

	^ 1 second
]

{ #category : 'private - timeout' }
MCPRunTestsCommandTearingDownBriefly >> resourceTearDownTimeLimit [

	^ 100 milliSeconds
]
