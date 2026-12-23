Extension { #name : 'KeyNotFound' }

{ #category : '*MCP-IDE' }
KeyNotFound >> mcpAddToolErrorDetailsTo: aDictionary [
	"For a method a class does not find, as Foo >> #bar raises: the superclass it inherits the method from, or else the selectors that resemble it, and that the selector is a String when it is one."

	| class method note selector |
	class := (self mcpMethodLookupContext ifNil: [ ^ aDictionary ]) receiver.
	selector := self mcpIsKeyAStringForASymbol
		            ifTrue: [ self key asSymbol ]
		            ifFalse: [ self key ].
	method := class lookupSelector: selector.
	note := self mcpNoteOn: method selector: selector in: class.
	aDictionary at: #note put: (self mcpIsKeyAStringForASymbol
			 ifTrue: [
					 '{1} A selector is a Symbol, and {2} is a String.' format: {
							 note.
							 self key printString } ]
			 ifFalse: [ note ]).
	method ifNil: [
			(MCPSelectorSuggestion selectorsLike: selector understoodBy: class) ifNotEmpty: [ :suggestions |
				aDictionary at: #suggestedSelectors put: suggestions ] ].
	^ aDictionary
]

{ #category : '*MCP-IDE' }
KeyNotFound >> mcpIsKeyAStringForASymbol [
	"A method dictionary compares its keys by identity, so a String finds no method, even one of the same characters."

	^ self key isString and: [ self key isSymbol not ]
]

{ #category : '*MCP-IDE' }
KeyNotFound >> mcpMethodLookupContext [
	"The frame of the class that was asked for a method it does not define, or nil when another dictionary missed a key."

	| context methods |
	context := self signalerContext ifNil: [ ^ nil ].
	methods := context receiver.
	(methods isKindOf: MethodDictionary) ifFalse: [ ^ nil ].
	^ context findContextSuchThat: [ :each | each receiver isBehavior and: [ each receiver methodDict == methods ] ]
]

{ #category : '*MCP-IDE' }
KeyNotFound >> mcpNoteOn: aMethodOrNil selector: aSelector in: aClass [
	"Where the method is that aClass runs for aSelector, or that there is none."

	aMethodOrNil ifNil: [
			^ '{1} has no method {2}.' format: {
					  aClass name.
					  aSelector } ].
	aMethodOrNil methodClass == aClass ifTrue: [
			^ '{1} defines {2}.' format: {
					  aClass name.
					  aSelector } ].
	^ '{1} inherits {2} from {3}. lookupSelector: finds inherited methods too.' format: {
			  aClass name.
			  aSelector.
			  aMethodOrNil methodClass name }
]

{ #category : '*MCP-IDE' }
KeyNotFound >> mcpSignalerContext [
	"A method that is not there is described from the class asked for it: the frames of its method dictionary say nothing more."

	^ self mcpMethodLookupContext ifNil: [ super mcpSignalerContext ]
]
