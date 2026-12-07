"
Tests calling a server's tools from code, as evaluate's code calls them through MCP class >> callTool:with:: what a call answers, how it is recorded, and what it refuses.
"
Class {
	#name : 'MCPToolCallerTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'private' }
MCPToolCallerTest >> evaluate: aString on: anMCP [
	"The text evaluate answers for aString, called on anMCP as a client calls it."

	^ ((anMCP rpcToolCall: 'evaluate' withParams: { ('code' -> aString) } asDictionary) at: #content) first at: #text
]

{ #category : 'private' }
MCPToolCallerTest >> livingProcessesNamed: aString except: someProcesses [
	"The processes so named, other than someProcesses, that are still alive once those being stopped have had time to end."

	| deadline living |
	deadline := Time millisecondClockValue + 10000.
	[
		living := Process allInstances select: [ :each |
			          each name = aString and: [ each isTerminated not and: [ (someProcesses includes: each) not ] ] ].
		living isNotEmpty and: [ Time millisecondClockValue < deadline ] ] whileTrue: [ (Delay forMilliseconds: 100) wait ].
	^ living
]

{ #category : 'running' }
MCPToolCallerTest >> setUp [

	super setUp.
	MCPToolRegistry default toolNamed: 'evaluate' ifAbsent: [ self skip: 'evaluate is not registered' ]
]

{ #category : 'tests' }
MCPToolCallerTest >> testACallFromCodeIsRecordedWithinTheCallRunningIt [

	| mcp records |
	mcp := MCP new.
	mcp observabilityEnabled: true.
	self evaluate: 'MCP callTool: ''package_search'' with: Dictionary new' on: mcp.
	records := mcp observability recentCallRecords.

	self assert: records size equals: 2.
	self assert: records first toolName equals: 'evaluate'.
	self assert: records first dispatchPath equals: 'direct'.
	self assert: records second toolName equals: 'package_search'.
	self assert: records second dispatchPath equals: 'via_code'
]

{ #category : 'tests' }
MCPToolCallerTest >> testACallRunningTheCodeThroughAnotherCallIsRefused [
	"The code a call runs cannot call that call's tool by way of another tool either."

	| mcp result |
	mcp := MCP new.
	result := MCPCurrentToolCaller
		          value: (MCPToolCaller server: mcp tool: (mcp toolRegistry toolNamed: 'evaluate' ifAbsent: [ nil ]) record: nil)
		          during: [
				          MCPCurrentToolCaller
					          value: (MCPToolCaller server: mcp tool: (mcp toolRegistry toolNamed: 'class_search' ifAbsent: [ nil ]) record: nil)
					          during: [ MCP callTool: 'evaluate' with: { (#code -> '1') } ] ].

	self assert: result isError.
	self assert: ((result structuredContent at: #error) at: #errorCode) equals: 'ToolCallsItself'
]

{ #category : 'tests' }
MCPToolCallerTest >> testAMissingToolAnswersTheToolsItMayHaveMeant [

	| result |
	result := MCP new callTool: 'clas_get' with: Dictionary new.

	self assert: result isError.
	self assert: ((result structuredContent at: #error) at: #errorCode) equals: 'ToolNotFound'.
	self assert: (((result structuredContent at: #error) at: #suggestedTools) includes: 'class_get')
]

{ #category : 'tests' }
MCPToolCallerTest >> testAResultAResponseCannotCarryIsTheToolsError [
	"Code gets the result object as the tool made it; a response carries its structured content as JSON, and one it cannot carry is the tool's error."

	| mcp response |
	mcp := MCP new.
	mcp useContentAndStructuredContentToolResponses.
	response := mcp executeTool: MCPUnencodableResultTestTool new withParams: Dictionary new dispatchPath: 'direct'.

	self assert: (response at: #isError ifAbsent: [ false ])
]

{ #category : 'tests' }
MCPToolCallerTest >> testAServerOutsideAnyCallRecordsTheCallsOfCodeOnTheirOwn [

	| mcp result records |
	mcp := MCP new.
	mcp observabilityEnabled: true.
	result := mcp callTool: 'package_search' with: nil.
	records := mcp observability recentCallRecords.

	self deny: result isError.
	self assert: records size equals: 1.
	self assert: records first toolName equals: 'package_search'.
	self assert: records first dispatchPath equals: 'via_code'
]

{ #category : 'tests' }
MCPToolCallerTest >> testArgumentsAreCheckedAgainstTheToolsSchema [

	| result |
	result := MCP new callTool: 'class_get' with: { (#nme -> 'Object') }.

	self assert: result isError.
	self assert: ((result structuredContent at: #error) at: #errorCode) equals: 'InvalidArguments'
]

{ #category : 'tests' }
MCPToolCallerTest >> testCodeCallingAnotherServerCallsItOnItsOwn [
	"A call is part of the call running the code only on the server serving that call: another server neither refuses that call's tool nor records within it."

	| mcp other result records |
	mcp := MCP new.
	other := MCP new.
	other observabilityEnabled: true.
	result := MCPCurrentToolCaller
		          value: (MCPToolCaller server: mcp tool: (mcp toolRegistry toolNamed: 'evaluate' ifAbsent: [ nil ]) record: nil)
		          during: [ other callTool: 'evaluate' with: { (#code -> '1') } ].
	records := other observability recentCallRecords.

	self deny: result isError.
	self assert: records size equals: 1.
	self assert: records first toolName equals: 'evaluate'.
	self assert: records first dispatchPath equals: 'via_code'
]

{ #category : 'tests' }
MCPToolCallerTest >> testCodeCannotCallItsOwnTool [
	"As tool_call cannot call itself, the code a call runs cannot call that call's tool."

	self
		assert: (self
				 evaluate:
				 '| result | result := MCP callTool: ''evaluate'' with: { #code -> ''1'' }. { result isError. (result structuredContent at: #error) at: #errorCode }'
				 on: MCP new)
		equals: '#(true ''ToolCallsItself'')'
]

{ #category : 'tests' }
MCPToolCallerTest >> testCodeGetsTheStructuredResultOfTheToolItCalls [

	self
		assert: (self
				 evaluate:
				 '| result | result := MCP callTool: ''class_search'' with: { #query -> ''MCPToolCaller'' }. result isError not and: [ (result structuredContent at: #data) notNil ]'
				 on: MCP new)
		equals: 'true'
]

{ #category : 'tests' }
MCPToolCallerTest >> testStoppingTheCodeStopsTheCodeOfTheToolsItCalled [
	"Code that calls a tool running code of its own waits for it in its process: stopping that process stops that code too, which nothing would stop otherwise."

	| others |
	MCPToolRegistry default toolNamed: 'profile_run' ifAbsent: [ self skip: 'profile_run is not registered' ].
	others := Process allInstances asIdentitySet.
	[
		MCP new rpcToolCall: 'evaluate' withParams: {
				('code' -> 'MCP callTool: ''profile_run'' with: { #code -> ''[ true ] whileTrue'' }').
				('timeoutSeconds' -> 1) } asDictionary.

		self assertEmpty: (self livingProcessesNamed: 'profile_run' except: others) ] ensure: [
		(self livingProcessesNamed: 'profile_run' except: others) do: [ :each | each terminate ] ]
]
