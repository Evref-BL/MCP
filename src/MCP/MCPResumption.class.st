"
I run the default action of a notification that reached the handler of a tool, so that whatever the action signals goes where it goes without a tool.

Pharo runs the default action of a notification nobody handles where it was signalled: what the action signals in turn goes to the handlers of the code first. In the handler of a tool, Pharo looks for a handler only beyond the tool's, and the code never hears of it. Pharo tells the two apart by the handler the notification names, so I take that name away while the action runs. What the code does not handle then arrives at the handler of the tool, as the notification did.
"
Class {
	#name : 'MCPResumption',
	#superclass : 'Object',
	#instVars : [
		'notification',
		'toolHandler',
		'surrounding'
	],
	#category : 'MCP-Tools',
	#package : 'MCP',
	#tag : 'Tools'
}

{ #category : 'instance creation' }
MCPResumption class >> of: aNotification surrounding: aBlock [
	"aBlock takes the block that runs the handlers of the code, and evaluates it."

	^ self new
		  setNotification: aNotification surrounding: aBlock;
		  yourself
]

{ #category : 'initialization' }
MCPResumption >> setNotification: aNotification surrounding: aBlock [

	notification := aNotification.
	toolHandler := aNotification privHandlerContext.
	surrounding := aBlock
]

{ #category : 'evaluating' }
MCPResumption >> value [
	"What the default action answers. Nothing it signals is unwound here, so that the stack of an error still says where it was signalled. The handlers it goes to run within whatever the tool set up around the default action, which surrounding can put aside meanwhile."

	notification privHandlerContext: nil.
	^ [
		  [ notification mcpDefaultAction ]
			  on: Exception
			  do: [ :raised | surrounding value: [ raised pass ] ] ] ensure: [ notification privHandlerContext: toolHandler ]
]
