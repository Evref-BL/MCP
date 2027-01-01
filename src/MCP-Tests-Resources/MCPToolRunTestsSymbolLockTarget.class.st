"
Fixture test case used by test_run tests: one test passes its time limit under the lock of the symbol table, where Pharo has one, and the other passes.
"
Class {
	#name : 'MCPToolRunTestsSymbolLockTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'accessing' }
MCPToolRunTestsSymbolLockTarget class >> defaultTimeLimit [

	^ 100 milliSeconds
]

{ #category : 'locking' }
MCPToolRunTestsSymbolLockTarget class >> underTheLockDo: aBlock [

	MCPSymbolTableLock semaphoreClass ifNil: [ aBlock value ] ifNotNil: [ :class | class singleInstance critical: aBlock ]
]

{ #category : 'tests' }
MCPToolRunTestsSymbolLockTarget >> testPasses [

	self assert: true
]

{ #category : 'tests' }
MCPToolRunTestsSymbolLockTarget >> testWaitsTooLongUnderTheLock [
	"This is a fixture test method; outlasting the class's time limit is intentional and exercised by MCP test-running tool tests."

	self class underTheLockDo: [ 3 seconds wait ]
]
