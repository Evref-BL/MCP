"
I write the JSON text that leaves the image: answers, notifications, and the lines of the files MCP logs to. Its lines end as a client expects, through MCPLineEndings, and it can always be encoded in UTF-8.

A Pharo string can hold characters UTF-8 has no bytes for: the surrogates, U+D800 to U+DFFF, and what lies above U+10FFFF, the last code point. Each is shown by its code, so that the text around it arrives and a reader sees which character it was. JSON's own escape would not do for a surrogate: strict readers refuse one that stands alone.

	MCPJSONWriter textOf: { 'before' . (String with: (Character value: 16rD800)) . 'after' }

answers the text [""before"",""<U+D800>"",""after""].

U+FFFF is a character UTF-8 can carry, but Zinc counts one byte too many for it, so it is written as JSON's escape and arrives as itself.
"
Class {
	#name : 'MCPJSONWriter',
	#superclass : 'Object',
	#category : 'MCP-Transport',
	#package : 'MCP',
	#tag : 'Transport'
}

{ #category : 'converting' }
MCPJSONWriter class >> encodable: aJSONText [
	"aJSONText itself when it can be sent as it is, or else a copy that writes each character that cannot be in another way."

	(self isEncodable: aJSONText) ifTrue: [ ^ aJSONText ].
	^ String streamContents: [ :stream |
			  aJSONText do: [ :each |
					  (self isEncodableCode: each asInteger)
						  ifTrue: [ stream nextPut: each ]
						  ifFalse: [ stream << (self textForCode: each asInteger) ] ] ]
]

{ #category : 'testing' }
MCPJSONWriter class >> isEncodable: aJSONText [
	"Whether every character of aJSONText can be sent as it is. A string of bytes is not searched, and another by its codes, since every answer passes here and a large one has a million of them."

	aJSONText isByteString ifTrue: [ ^ true ].
	1 to: aJSONText size do: [ :index | (self isEncodableCode: (aJSONText basicAt: index)) ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'testing' }
MCPJSONWriter class >> isEncodableCode: anInteger [
	"Whether the character of this code can be sent as it is. UTF-8 has no bytes for a surrogate, which is half of a UTF-16 pair and no character, or above the last code point. It has three for U+FFFF, but Zinc counts four: the length it announced would be one byte too long, and the client would wait for that byte until the connection closes."

	^ anInteger < 16rD800 or: [ anInteger > 16rDFFF and: [ anInteger <= 16r10FFFF and: [ anInteger ~= 16rFFFF ] ] ]
]

{ #category : 'converting' }
MCPJSONWriter class >> textForCode: anInteger [
	"What stands for a character that cannot be sent as it is: JSON's escape for U+FFFF, which the reader gets back as that character, and the code itself for one that is not Unicode's."

	anInteger = 16rFFFF ifTrue: [ ^ '\uFFFF' ].
	^ '<U+{1}>' format: { anInteger printStringHex }
]

{ #category : 'writing' }
MCPJSONWriter class >> textOf: aJSONValue [
	"The JSON text of aJSONValue, for a reader outside the image. The finished text is what is made encodable, so that a dictionary's keys are too."

	^ self encodable: (STONJSON toString: (MCPLineEndings leaving: aJSONValue))
]
