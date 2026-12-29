"
I bound the text of a failure, which may print a whole collection: the error of a wrong index prints all the elements before it is asked anything. The beginning and the end stay, since an error names what it is about in one of them, and what I leave out in between is counted.

	MCPFailureText cut: (Array new: 5000) printString
"
Class {
	#name : 'MCPFailureText',
	#superclass : 'Object',
	#category : 'MCP-Tools',
	#package : 'MCP',
	#tag : 'Tools'
}

{ #category : 'accessing' }
MCPFailureText class >> characterLimit [
	"How much of a text is kept: enough for the two strings a failed assertion compares, or what git says of a failure."

	^ 2000
]

{ #category : 'converting' }
MCPFailureText class >> cut: aString [
	"aString when it is short enough, else its beginning and its end, with the number of characters left out between them."

	| endSize startSize |
	aString size <= self characterLimit ifTrue: [ ^ aString ].
	endSize := self characterLimit // 4.
	startSize := self characterLimit - endSize.
	^ '{1} [cut: {2} characters left out] {3}' format: {
			  (aString first: startSize).
			  (aString size - startSize - endSize).
			  (aString last: endSize) }
]
