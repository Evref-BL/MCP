"
Notification fixture whose default action is a block, so that a test says in place what the default action does.

	MCPToolBlockNotification signalRunning: [ Halt now ]
"
Class {
	#name : 'MCPToolBlockNotification',
	#superclass : 'Notification',
	#instVars : [
		'block'
	],
	#category : 'MCP-Tests-Resources-Notifications',
	#package : 'MCP-Tests-Resources',
	#tag : 'Notifications'
}

{ #category : 'signalling' }
MCPToolBlockNotification class >> signalRunning: aBlock [
	"Signal a notification whose default action evaluates aBlock."

	^ self new
		  block: aBlock;
		  signal
]

{ #category : 'accessing' }
MCPToolBlockNotification >> block: aBlock [

	block := aBlock
]

{ #category : 'handling' }
MCPToolBlockNotification >> defaultAction [

	^ block value
]
