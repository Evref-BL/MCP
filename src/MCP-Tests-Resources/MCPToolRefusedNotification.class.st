"
Notification fixture that the boundary around a tool call refuses to resume, as it refuses RBRefactoringWarning, with the observable default action of its superclass.
"
Class {
	#name : 'MCPToolRefusedNotification',
	#superclass : 'MCPToolDefaultActionNotification',
	#category : 'MCP-Tests-Resources-Notifications',
	#package : 'MCP-Tests-Resources',
	#tag : 'Notifications'
}

{ #category : 'handling' }
MCPToolRefusedNotification >> mcpResumesAtToolBoundary [

	^ false
]
