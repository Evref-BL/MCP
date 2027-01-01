"
Fixture test case used by test_run tests: some tests raise what no handler of SUnit takes, a halt or an exception that is no error, directly or in the default action of a notification. Each must count alone, as its name says, and the others keep their results.
"
Class {
	#name : 'MCPToolRunTestsHaltingTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'accessing' }
MCPToolRunTestsHaltingTarget >> haltClass [
	"Looked up by name, as a critique refuses a reference to it."

	^ self class environment at: #Halt
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testAFailureOfADefaultActionIsAFailure [

	MCPToolBlockNotification signalRunning: [ self fail: 'fixture failed' ]
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testAHaltIsAnError [
	"This is a fixture test method; the halt is intentional and exercised by MCP test-running tool tests."

	self halt
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testAHaltOfADefaultActionIsAnError [

	MCPToolBlockNotification signalRunning: [ self haltClass signal: 'fixture halted' ]
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testASkipOfADefaultActionIsASkip [

	MCPToolBlockNotification signalRunning: [ self skip: 'fixture skipped' ]
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testAnErrorOfADefaultActionIsAnError [

	MCPToolBlockNotification signalRunning: [ Error signal: 'fixture broken' ]
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testAnExceptionIsAnError [

	Exception signal: 'fixture raised'
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testAnExpectedFailureOfADefaultActionPasses [

	self should: [ MCPToolBlockNotification signalRunning: [ TestFailure signal: 'fixture failed' ] ] raise: TestFailure
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testAnExpectedHaltPasses [

	self should: [ self haltClass signal: 'fixture halted' ] raise: self haltClass
]

{ #category : 'tests' }
MCPToolRunTestsHaltingTarget >> testPasses [

	self assert: true
]
