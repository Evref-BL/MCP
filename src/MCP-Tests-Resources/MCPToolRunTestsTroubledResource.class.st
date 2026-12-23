"
Fixture test resource whose tearDown does what a test asks of it, such as signal an error, fail an assertion or take too long.
"
Class {
	#name : 'MCPToolRunTestsTroubledResource',
	#superclass : 'TestResource',
	#classVars : [
		'Trouble'
	],
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests-Resources'
}

{ #category : 'running' }
MCPToolRunTestsTroubledResource class >> tearDownDoing: aBlock during: anotherBlock [
	"What anotherBlock answers, with every tearDown running aBlock."

	^ [
		  Trouble := aBlock.
		  anotherBlock value ] ensure: [
			  Trouble := nil.
			  self reset ]
]

{ #category : 'accessing' }
MCPToolRunTestsTroubledResource class >> trouble [

	^ Trouble
]

{ #category : 'running' }
MCPToolRunTestsTroubledResource >> tearDown [

	self class trouble value.
	super tearDown
]
