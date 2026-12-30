"
I keep the header fields of an HTTP message while a call is served, and give them back when the call built the class that holds them again.

A class built again under another superclass passes on only the instance variables of the same name. The one that held the fields can go away with the old superclass. A `repository_reload` of Zinc does that on Pharo 9: ZnMultiValueDictionary leaves Dictionary for OrderedDictionary. Zinc reads the headers of the request once more to write the response, so without them it closed the connection before the client had its answer.

I compare the instance variables of that class before and after the call. When they are the same, the message keeps the headers it has.

For example, this answers what the block answers, and both messages have their fields after it:

    MCPKeptHeaders ofAll: { request. response } during: [ self handleJSON: request contents ]
"
Class {
	#name : 'MCPKeptHeaders',
	#superclass : 'Object',
	#instVars : [
		'message',
		'variables',
		'fields'
	],
	#category : 'MCP-Transport',
	#package : 'MCP',
	#tag : 'Transport'
}

{ #category : 'instance creation' }
MCPKeptHeaders class >> of: aMessage [

	^ self new
		  keepHeadersOf: aMessage;
		  yourself
]

{ #category : 'keeping' }
MCPKeptHeaders class >> ofAll: someMessages during: aBlock [
	"Answer the value of aBlock, after which each of the messages has its header fields."

	| kept |
	kept := someMessages collect: [ :each | self of: each ].
	^ aBlock ensure: [ kept do: [ :each | each restore ] ]
]

{ #category : 'keeping' }
MCPKeptHeaders >> keepHeadersOf: aMessage [

	message := aMessage.
	variables := self variablesHoldingFields.
	fields := OrderedCollection new.
	message headers headersDo: [ :name :value | fields add: name -> value ]
]

{ #category : 'keeping' }
MCPKeptHeaders >> restore [
	"Give the message new headers with the fields it had, when those it has may have lost them."

	| headers |
	self variablesHoldingFields = variables ifTrue: [ ^ self ].
	headers := ZnHeaders new.
	fields do: [ :each | headers at: each key add: each value ].
	message headers: headers
]

{ #category : 'private' }
MCPKeptHeaders >> variablesHoldingFields [
	"The names of the instance variables of the collection in which the message has its header fields."

	^ message headers headers class allInstVarNames
]
