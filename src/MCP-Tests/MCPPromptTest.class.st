"
Tests the prompt half of the protocol: listing, getting, argument validation, and the capability that follows from what the server holds.
"
Class {
	#name : 'MCPPromptTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Prompts',
	#package : 'MCP-Tests',
	#tag : 'Prompts'
}

{ #category : 'private' }
MCPPromptTest >> serverWithGreeting [

	^ self mcpWithoutObservabilityExport
		  onlyPrompts: { MCPGreetingTestPrompt };
		  yourself
]

{ #category : 'tests' }
MCPPromptTest >> testATextPromptFillsInItsArguments [
	"Each {{argument}} stands for its value, or for nothing when it was not given. Other braces stay as written, and a value is never read for placeholders of its own."

	| prompt |
	prompt := (MCPTextPrompt named: 'review')
		          arguments: {
				          (MCPStructurePromptArgument name: 'class' description: nil required: true).
				          (MCPStructurePromptArgument name: 'focus' description: nil required: false) };
		          messages: {
				          ('user' -> 'Review {{class}}{{ focus }}: { 1. 2 }, {{other}}, {{{class}}}.').
				          ('assistant' -> 'On {{class}}?') };
		          yourself.
	self
		assert:
		((prompt messagesFor: { ('class' -> 'Foo {{focus}}') } asDictionary) collect: [ :each | each role -> each content text ])
		equals: {
				('user' -> 'Review Foo {{focus}}: { 1. 2 }, {{other}}, {Foo {{focus}}}.').
				('assistant' -> 'On Foo {{focus}}?') }
]

{ #category : 'tests' }
MCPPromptTest >> testATextPromptIsServedLikeAnyPrompt [

	| server result |
	server := self mcpWithoutObservabilityExport.
	server onlyPrompts: { ((MCPTextPrompt named: 'review')
			 description: 'Review one class.';
			 arguments: { (MCPStructurePromptArgument name: 'class' description: 'The class.' required: true) };
			 messages: { ('user' -> 'Review {{class}}.') };
			 yourself) }.
	self assert: (server rpcPromptsList at: #prompts) first equals: {
			(#name -> 'review').
			(#description -> 'Review one class.').
			(#arguments -> { {
				 (#name -> 'class').
				 (#description -> 'The class.').
				 (#required -> true) } asDictionary }) } asDictionary.
	result := server rpcPromptGet: 'review' arguments: { ('class' -> 'Foo') } asDictionary.
	self assert: (result at: #description) equals: 'Review one class.'.
	self assert: (((result at: #messages) first at: #content) at: #text) equals: 'Review Foo.'.
	self should: [ server rpcPromptGet: 'review' arguments: Dictionary new ] raise: MCPMissingPromptArgument
]

{ #category : 'tests' }
MCPPromptTest >> testCapabilitiesLeaveOutPromptsWhenThereAreNone [
	"A stock server ships no prompts, so it must not claim the domain."

	| capabilities |
	capabilities := self mcpWithoutObservabilityExport advertisedCapabilities asJRPCJSON.
	self deny: (capabilities includesKey: #prompts).
	self assert: (capabilities includesKey: #tools)
]

{ #category : 'tests' }
MCPPromptTest >> testCapabilitiesNamePromptsOnceOneIsRegistered [

	| capabilities |
	capabilities := self serverWithGreeting advertisedCapabilities asJRPCJSON.
	self assert: (capabilities includesKey: #prompts).
	self assert: ((capabilities at: #prompts) at: #listChanged)
]

{ #category : 'tests' }
MCPPromptTest >> testGettingAPromptAnswersItsMessages [

	| result |
	result := self serverWithGreeting rpcPromptGet: 'greet' arguments: { ('who' -> 'world') } asDictionary.
	self assert: (result at: #description) equals: 'Greets someone.'.
	self assert: (result at: #messages) size equals: 1.
	self assert: ((result at: #messages) first at: #role) equals: 'user'.
	self assert: (((result at: #messages) first at: #content) at: #text) equals: 'Hello, world!'.
	self assert: (((result at: #messages) first at: #content) at: #type) equals: 'text'
]

{ #category : 'tests' }
MCPPromptTest >> testGettingAPromptUsesSuppliedOptionalArguments [

	| result |
	result := self serverWithGreeting
		          rpcPromptGet: 'greet'
		          arguments: {
				          ('who' -> 'world').
				          ('greeting' -> 'Goodbye') } asDictionary.
	self assert: (((result at: #messages) first at: #content) at: #text) equals: 'Goodbye, world!'
]

{ #category : 'tests' }
MCPPromptTest >> testOmittingARequiredArgumentIsInvalidParams [

	| raised |
	raised := [
	          self serverWithGreeting rpcPromptGet: 'greet' arguments: Dictionary new.
	          nil ] on: MCPMissingPromptArgument do: [ :error | error ].
	self assert: raised missingArguments equals: #( 'who' ).
	self assert: (raised isKindOf: JRPCInvalidParameters)
]

{ #category : 'tests' }
MCPPromptTest >> testPromptsGetReturnsInvalidParamsWhenPromptIsUnknown [

	| response |
	response := self handleJSON: '{"jsonrpc":"2.0","id":1,"method":"prompts/get","params":{"name":"missing"}}'.
	self assert: (response includesSubstring: '"code":-32602').
	self assert: (response includesSubstring: '"message":"Invalid method parameter(s)."').
	self assert: (response includesSubstring: '"prompt":"missing"')
]

{ #category : 'tests' }
MCPPromptTest >> testPromptsListCarriesTheDeclaredArguments [

	| prompt |
	prompt := (self serverWithGreeting rpcPromptsList at: #prompts) first.
	self assert: (prompt at: #name) equals: 'greet'.
	self assert: (prompt at: #title) equals: 'Greet Someone'.
	self assert: ((prompt at: #arguments) collect: [ :each | each at: #name ]) equals: #( 'who' 'greeting' ).
	self assert: ((prompt at: #arguments) first at: #required).
	self deny: ((prompt at: #arguments) second at: #required)
]

{ #category : 'tests' }
MCPPromptTest >> testPromptsListReturnsEmptyPromptList [

	| response |
	response := self handleJSON: '{"jsonrpc":"2.0","id":1,"method":"prompts/list"}'.
	self assert: (response includesSubstring: '"result":{"prompts":[]}')
]
