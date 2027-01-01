"
Fixture test case used by test_run tests: tests that wait at a gate where no exception can be signalled in their process, in a call to a library whose callback waits, run by the VM's own thread or by a worker's, or suspended. Some get there only once the timeout stopped them, in an ensure: block or in the tearDown. A test of them opens the gate, and then waits for them to end. Others outlast a time limit where it takes care to stop them: right after such a call or under the lock of the symbol table, in the default action of a notification, or once they handled the timeout themselves.

"
Class {
	#name : 'MCPToolRunTestsHeldTarget',
	#superclass : 'TestCase',
	#classInstVars : [
		'gate',
		'ended'
	],
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'waiting' }
MCPToolRunTestsHeldTarget class >> noteEnd [

	ended ifNotNil: [ :semaphore | semaphore signal ]
]

{ #category : 'waiting' }
MCPToolRunTestsHeldTarget class >> openGate [
	"Let the waiting test go on, and answer whether it ended soon after."

	| hasEnded |
	gate ifNil: [ ^ true ].
	gate signal.
	hasEnded := (ended waitTimeoutSeconds: 10) not.
	ended signal.
	^ hasEnded
]

{ #category : 'waiting' }
MCPToolRunTestsHeldTarget class >> shutGateDuring: aBlock [
	"Evaluate aBlock, during which the tests wait at the gate until openGate, and which leaves none of them behind."

	gate := Semaphore new.
	ended := Semaphore new.
	aBlock ensure: [
			self openGate.
			gate := nil ]
]

{ #category : 'waiting' }
MCPToolRunTestsHeldTarget class >> waitAtGate [
	"Once open, the gate stays open. The end openGate waits for is that of the test at the gate, so the tests that ended before it no longer count."

	gate ifNil: [ ^ self ].
	ended initSignals.
	gate wait.
	gate signal
]

{ #category : 'private' }
MCPToolRunTestsHeldTarget >> callingBack: aBlock from: aLibrary sort: sortBlock [
	"Have sortBlock sort two numbers with the C function qsort of aLibrary, which calls aBlock back to compare them."

	| callback values |
	callback := FFICallback signature: #( int #( const void #* first #, const void #* second ) ) block: [ :first :second |
			            aBlock value.
			            0 ].
	callback ffiLibrary: aLibrary.
	values := FFIExternalArray externalNewType: 'double' size: 2.
	[ sortBlock value: values value: callback ] ensure: [ values free ]
]

{ #category : 'private' }
MCPToolRunTestsHeldTarget >> sortByVM: values count: count size: size with: callback [
	"The VM's own thread runs the function. Pharo binds a method that calls a function to the library of its first call, so each library has a method."

	^ self ffiCall: #( void qsort #( FFIExternalArray values #, size_t count #, size_t size #, FFICallback callback ) ) module: LibC
]

{ #category : 'private' }
MCPToolRunTestsHeldTarget >> sortByWorker: values count: count size: size with: callback [
	"The thread of a worker runs the function."

	^ self
		  ffiCall: #( void qsort #( FFIExternalArray values #, size_t count #, size_t size #, FFICallback callback ) )
		  module: MCPTestWorkerLibC
]

{ #category : 'private' }
MCPToolRunTestsHeldTarget >> sortCallingBack: aBlock [

	self callingBack: aBlock from: LibC sort: [ :values :callback |
			self
				sortByVM: values
				count: 2
				size: 8
				with: callback ]
]

{ #category : 'private' }
MCPToolRunTestsHeldTarget >> sortCallingBackFromAWorker: aBlock [

	self callingBack: aBlock from: MCPTestWorkerLibC sort: [ :values :callback |
			self
				sortByWorker: values
				count: 2
				size: 8
				with: callback ]
]

{ #category : 'private' }
MCPToolRunTestsHeldTarget >> suspendAtGate [
	"Suspend the process of the test until the gate opens."

	| process |
	process := Processor activeProcess.
	[
		self class waitAtGate.
		process resume ] fork.
	process suspend
]

{ #category : 'running' }
MCPToolRunTestsHeldTarget >> tearDown [

	[ self selector = #testIsSuspendedInItsTearDown ifTrue: [ self suspendAtGate ] ] ensure: [
			self class noteEnd.
			super tearDown ]
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testIsHeldByACallback [

	self sortCallingBack: [ self class waitAtGate ]
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testIsHeldByAWorker [

	self sortCallingBackFromAWorker: [ self class waitAtGate ]
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testIsHeldByAWorkerOnceStopped [

	[ 10 seconds wait ] ensure: [ self sortCallingBackFromAWorker: [ self class waitAtGate ] ]
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testIsHeldForAWhile [

	self sortCallingBack: [ 200 milliSeconds wait ].
	10 seconds wait
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testIsHeldOnceStopped [
	"What runs as the test is stopped calls the library."

	[ 10 seconds wait ] ensure: [ self sortCallingBack: [ self class waitAtGate ] ]
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testIsLockedForAWhile [

	MCPToolRunTestsSymbolLockTarget underTheLockDo: [ 200 milliSeconds wait ].
	10 seconds wait
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testIsSuspended [

	self suspendAtGate
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testIsSuspendedInItsTearDown [
	"The tearDown looks for this test."

	10 seconds wait
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testNotifiesForLong [

	MCPToolBlockNotification signalRunning: [ 10 seconds wait ]
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testPasses [

	self assert: true
]

{ #category : 'tests' }
MCPToolRunTestsHeldTarget >> testRunsOnOnceStopped [
	"The test handles the timeout itself."

	[ 10 seconds wait ]
		on: Exception
		do: [ :timeout | timeout return ].
	10 seconds wait
]
