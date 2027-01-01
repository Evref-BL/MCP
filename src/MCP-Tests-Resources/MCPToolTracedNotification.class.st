"
Fixture for the Transcript of an evaluation: its default action writes there, as an image with a window does for its own notifications.
"
Class {
	#name : 'MCPToolTracedNotification',
	#superclass : 'Notification',
	#category : 'MCP-Tests-Resources-Notifications',
	#package : 'MCP-Tests-Resources',
	#tag : 'Notifications'
}

{ #category : 'handling' }
MCPToolTracedNotification >> defaultAction [

	Transcript
		show: 'traced';
		cr
]
