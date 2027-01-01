"
Tests that a server outlives a load of Zinc: it answers the options Zinc defines after the server started, with the values the server had for the others.

A test adds an option to ZnOptions, as a load does, and removes it. Pharo 9 has no options, so its server keeps none.
"
Class {
	#name : 'MCPServerOptionsTest',
	#superclass : 'MCPTestCase',
	#instVars : [
		'server',
		'optionsClass'
	],
	#category : 'MCP-Tests-Transport',
	#package : 'MCP-Tests',
	#tag : 'Transport'
}

{ #category : 'private' }
MCPServerOptionsTest >> defineNewOption [

	optionsClass class
		compile: (String streamContents: [ :stream | stream << self newOption << ' <znOption> ^ #unlimited' ])
		classified: '*' , self class package name
]

{ #category : 'private' }
MCPServerOptionsTest >> newOption [

	^ #mcpTestOption
]

{ #category : 'running' }
MCPServerOptionsTest >> setUp [

	super setUp.
	server := MCPSocketSafeZnServer new.
	server
		bindingAddress: #[ 127 0 0 1 ];
		port: 0
]

{ #category : 'private' }
MCPServerOptionsTest >> skipWithoutOptions [

	optionsClass := self class environment at: #ZnOptions ifAbsent: [ self skip: 'Zinc has no options.' ]
]

{ #category : 'running' }
MCPServerOptionsTest >> tearDown [

	optionsClass ifNotNil: [ optionsClass class removeSelector: self newOption ].
	server stop.
	super tearDown
]

{ #category : 'tests' }
MCPServerOptionsTest >> testAnOptionDefinedAfterTheServerStartedHasItsDefault [

	| options |
	self skipWithoutOptions.
	options := server localOptions.
	self should: [ options at: self newOption ] raise: KeyNotFound.
	self defineNewOption.
	self assert: (options at: self newOption) equals: #unlimited
]

{ #category : 'tests' }
MCPServerOptionsTest >> testAnOptionDefinedAfterTheServerStartedLeavesTheOthersAsTheyWere [

	| given kept options |
	self skipWithoutOptions.
	given := optionsClass globalDefault clone.
	given at: #serverString put: 'Given to the server before'.
	server instVarNamed: 'newOptions' put: given.
	options := server localOptions.
	options at: #maximumEntitySize put: 1234.
	kept := options allBindings.
	self defineNewOption.
	self assert: (options at: self newOption) equals: #unlimited.
	kept keysAndValuesDo: [ :key :value | self assert: (options at: key) equals: value ].
	self assert: (options at: #serverString) equals: 'Given to the server before'.
	self assert: (options at: #maximumEntitySize) equals: 1234
]

{ #category : 'tests' }
MCPServerOptionsTest >> testAnOptionDefinedAfterTheServerStartedTakesAValue [

	| options |
	self skipWithoutOptions.
	options := server localOptions.
	self defineNewOption.
	options at: self newOption put: #limited.
	self assert: (options at: self newOption) equals: #limited.
	self assert: (optionsClass perform: self newOption) equals: #unlimited
]
