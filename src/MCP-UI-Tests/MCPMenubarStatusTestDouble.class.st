"
A menubar status that counts the times it is told to build the menubar again, and leaves the menubar as it is.
"
Class {
	#name : 'MCPMenubarStatusTestDouble',
	#superclass : 'MCPMenubarStatus',
	#classInstVars : [
		'refreshCount'
	],
	#category : 'MCP-UI-Tests-Support',
	#package : 'MCP-UI-Tests',
	#tag : 'Support'
}

{ #category : 'event handling' }
MCPMenubarStatusTestDouble class >> refresh [

	refreshCount := self refreshCount + 1
]

{ #category : 'accessing' }
MCPMenubarStatusTestDouble class >> refreshCount [

	^ refreshCount ifNil: [ 0 ]
]

{ #category : 'class initialization' }
MCPMenubarStatusTestDouble class >> unsubscribe [

	ZnLogEvent announcer unsubscribe: self.
	refreshCount := nil
]
