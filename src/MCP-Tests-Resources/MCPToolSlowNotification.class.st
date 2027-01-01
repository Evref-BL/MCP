"
Notification fixture whose default action outlasts the time limit of the test that signals it.
"
Class {
	#name : 'MCPToolSlowNotification',
	#superclass : 'Notification',
	#category : 'MCP-Tests-Resources-Notifications',
	#package : 'MCP-Tests-Resources',
	#tag : 'Notifications'
}

{ #category : 'handling' }
MCPToolSlowNotification >> defaultAction [

	(Delay forSeconds: 3) wait
]
