"
A page of the hits of a critique run, with a sentence on the run when the time limit stopped it before the page was full.
"
Class {
	#name : 'MCPCritiquePage',
	#superclass : 'MCPPaginationResult',
	#instVars : [
		'note'
	],
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'accessing' }
MCPCritiquePage >> note [
	"Nil when there is nothing to say."

	^ note
]

{ #category : 'accessing' }
MCPCritiquePage >> note: aString [

	note := aString
]
