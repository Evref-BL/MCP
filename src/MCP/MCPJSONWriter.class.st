"
I write the JSON text that leaves the image: answers, notifications, and the lines of the files MCP logs to. Its lines end as a client expects, through MCPLineEndings, and it can always be encoded in UTF-8.

A Pharo string can hold characters UTF-8 has no bytes for: the surrogates, U+D800 to U+DFFF, and what lies above U+10FFFF, the last code point. Each is shown by its code, so that the text around it arrives and a reader sees which character it was. JSON's own escape would not do for a surrogate: strict readers refuse one that stands alone.

	MCPJSONWriter textOf: { 'before' . (String with: (Character value: 16rD800)) . 'after' }

answers the text [""before"",""<U+D800>"",""after""].
"
Class {
	#name : 'MCPJSONWriter',
	#superclass : 'Object',
	#category : 'MCP-Transport',
	#package : 'MCP',
	#tag : 'Transport'
}

{ #category : 'converting' }
MCPJSONWriter class >> encodable: aString [
	"aString itself when UTF-8 can carry it, or else a copy that shows each character it cannot carry by its code."

	(self isEncodable: aString) ifTrue: [ ^ aString ].
	^ String streamContents: [ :stream |
			  aString do: [ :each |
					  (self isEncodableCode: each asInteger)
						  ifTrue: [ stream nextPut: each ]
						  ifFalse: [ stream << '<U+' << each asInteger printStringHex << '>' ] ] ]
]

{ #category : 'testing' }
MCPJSONWriter class >> isEncodable: aString [
	"Whether UTF-8 can carry every character of aString. A string of bytes is not searched, and another by its codes, since every answer passes here and a large one has a million of them."

	aString isByteString ifTrue: [ ^ true ].
	1 to: aString size do: [ :index | (self isEncodableCode: (aString basicAt: index)) ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'testing' }
MCPJSONWriter class >> isEncodableCode: anInteger [
	"Whether UTF-8 has bytes for the character of this code: it has none for a surrogate, which is half of a UTF-16 pair and no character, or above the last code point."

	^ anInteger < 16rD800 or: [ anInteger > 16rDFFF and: [ anInteger <= 16r10FFFF ] ]
]

{ #category : 'writing' }
MCPJSONWriter class >> textOf: aJSONValue [
	"The JSON text of aJSONValue, for a reader outside the image. The finished text is what is made encodable, so that a dictionary's keys are too."

	^ self encodable: (STONJSON toString: (MCPLineEndings leaving: aJSONValue))
]
