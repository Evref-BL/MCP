"
Notification fixture with an observable default action.
"
Class {
	#name : 'MCPToolDefaultActionNotification',
	#superclass : 'Notification',
	#category : 'MCP-Tests-Resources-Notifications',
	#package : 'MCP-Tests-Resources',
	#tag : 'Notifications'
}

{ #category : 'handling' }
MCPToolDefaultActionNotification >> defaultAction [

	^ #mcpDefaultAction
]
