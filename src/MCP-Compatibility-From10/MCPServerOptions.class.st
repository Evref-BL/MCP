"
The options an MCP server runs with, which know every option Zinc defines, those defined since they were made included.

Zinc reads each option once, when it makes its default options, and a server keeps what it made of them for as long as it runs. A Zinc loaded over the one that serves the call asks the server for options that did not exist then. ZnOptions fails for these: the server stops listening, and a headless image quits. I read Zinc's definitions again instead, and keep the values I had.

	options := MCPServerOptions over: ZnOptions globalDefault.
	options at: #maximumEntitySize
"
Class {
	#name : 'MCPServerOptions',
	#superclass : 'ZnOptions',
	#category : 'MCP-Compatibility-From10-Transport',
	#package : 'MCP-Compatibility-From10',
	#tag : 'Transport'
}

{ #category : 'instance creation' }
MCPServerOptions class >> over: someOptions [
	"Options of their own, which answer what someOptions do until they are given another value."

	^ self new
		  parent: someOptions;
		  writable: true;
		  yourself
]

{ #category : 'accessing' }
MCPServerOptions >> at: aKey [

	self learn: aKey.
	^ super at: aKey
]

{ #category : 'accessing' }
MCPServerOptions >> at: aKey put: aValue [

	self learn: aKey.
	^ super at: aKey put: aValue
]

{ #category : 'private' }
MCPServerOptions >> learn: aKey [
	"Take the definitions Zinc has now under the values I had, when none of these is for aKey. A process that reads me meanwhile finds either parent whole."

	(self includesKey: aKey) ifTrue: [ ^ self ].
	parent := ZnOptions root clone
		          options: parent allBindings;
		          yourself
]
