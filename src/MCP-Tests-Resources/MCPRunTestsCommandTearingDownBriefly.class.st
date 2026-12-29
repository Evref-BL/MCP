"
A test-running command that gives the test a timeout interrupts the shortest time SUnit takes for its tearDown, a test resource as little, and a call to a library half a second, rather than the command's, so that a test of those limits answers sooner.
"
Class {
	#name : 'MCPRunTestsCommandTearingDownBriefly',
	#superclass : 'MCPRunTestsCommand',
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests-Resources'
}

{ #category : 'private - timeout' }
MCPRunTestsCommandTearingDownBriefly >> interruptedTearDownTimeLimit [

	^ 100 milliSeconds
]

{ #category : 'private - held' }
MCPRunTestsCommandTearingDownBriefly >> libraryCallTimeLimit [

	^ 500 milliSeconds
]

{ #category : 'private - timeout' }
MCPRunTestsCommandTearingDownBriefly >> resourceTearDownTimeLimit [

	^ 100 milliSeconds
]
