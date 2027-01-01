"
Tests that a request and its response keep their header fields when the call being served builds the class that holds them again.

A Zinc version that gives ZnMultiValueDictionary another superclass does that. The tests do it to a class of their own, `MCPKeptHeadersTestFields`, which holds the fields of one message.

For example, `testACallThatRebuildsTheClassOfTheFieldsIsAnswered` posts a `class_update` of that class, and reads the headers of the request once it is answered.
"
Class {
	#name : 'MCPKeptHeadersTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Transport',
	#package : 'MCP-Tests',
	#tag : 'Transport'
}

{ #category : 'private' }
MCPKeptHeadersTest >> fieldsClassName [

	^ 'MCPKeptHeadersTestFields'
]

{ #category : 'private' }
MCPKeptHeadersTest >> fieldsUnder: aSuperclassName [
	"Define the class of the fields, or build it again, under that superclass."

	^ self
		  createClassNamed: self fieldsClassName
		  superclassName: aSuperclassName
		  slots: #(  )
		  classSlots: #(  )
]

{ #category : 'private - classes' }
MCPKeptHeadersTest >> fixtureClassNames [

	^ { self fieldsClassName }
]

{ #category : 'private' }
MCPKeptHeadersTest >> holdFieldsOf: aMessage [
	"Have an instance of the test's own class hold the header fields of the message, the values of one name together."

	| fields |
	fields := (self fieldsUnder: 'Dictionary') new.
	aMessage headers headers keysDo: [ :name | fields at: name put: (aMessage headers at: name) ].
	aMessage headers instVarNamed: #headers put: fields
]

{ #category : 'private' }
MCPKeptHeadersTest >> requestCalling: aToolName with: someArguments [

	| request |
	request := ZnRequest method: #POST url: ZnUrl new.
	request entity: (ZnEntity json: (STONJSON toString: {
					  (#jsonrpc -> '2.0').
					  (#id -> 1).
					  (#method -> 'tools/call').
					  (#params -> {
						   (#name -> aToolName).
						   (#arguments -> someArguments) } asDictionary) } asDictionary)).
	request headers at: 'Accept' put: 'application/json, text/event-stream'.
	^ request
]

{ #category : 'tests' }
MCPKeptHeadersTest >> testACallThatRebuildsTheClassOfTheFieldsIsAnswered [

	| request response |
	request := self requestCalling: 'class_update' with: {
			           (#name -> self fieldsClassName).
			           (#superclass -> 'OrderedDictionary') } asDictionary.
	self holdFieldsOf: request.
	response := self mcpWithoutObservabilityExport server answer: request with: ZnResponse new.
	self assert: response code equals: 200.
	self assert: (self classNamed: self fieldsClassName) superclass equals: OrderedDictionary.
	self deny: request wantsConnectionClose.
	self assert: (request headers at: 'Accept') equals: 'application/json, text/event-stream'
]

{ #category : 'tests' }
MCPKeptHeadersTest >> testARebuiltClassGivesTheFieldsOfEachMessageBack [

	| request response |
	request := ZnRequest get: ZnUrl new.
	request headers
		at: 'X-Fruit' add: 'apple';
		at: 'X-Fruit' add: 'pear'.
	self holdFieldsOf: request.
	response := ZnResponse new.
	self holdFieldsOf: response.
	self
		assert: (MCPKeptHeaders
				 ofAll: {
						 request.
						 response }
				 during: [
						 self fieldsUnder: 'OrderedDictionary'.
						 42 ])
		equals: 42.
	self assert: (request headers at: 'X-Fruit') equals: #( 'apple' 'pear' ).
	self assertEmpty: response headers.
	response entity: (ZnEntity json: '{}').
	self assert: response contentLength equals: 2
]

{ #category : 'tests' }
MCPKeptHeadersTest >> testHeadersOfAClassLeftAsItWasStayTheSame [

	| request headers |
	request := ZnRequest get: ZnUrl new.
	headers := request headers.
	MCPKeptHeaders ofAll: { request } during: [ headers at: 'X-Fruit' put: 'apple' ].
	self assert: request headers identicalTo: headers.
	self assert: (headers at: 'X-Fruit') equals: 'apple'
]
