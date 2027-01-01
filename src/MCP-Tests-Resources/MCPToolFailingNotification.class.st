"
Notification fixture whose default action signals an error, as Metacello's does for two versions of a project.
"
Class {
	#name : 'MCPToolFailingNotification',
	#superclass : 'Notification',
	#category : 'MCP-Tests-Resources-Notifications',
	#package : 'MCP-Tests-Resources',
	#tag : 'Notifications'
}

{ #category : 'handling' }
MCPToolFailingNotification >> defaultAction [

	^ ZeroDivide new signal: 'No default'
]
