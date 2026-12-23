Extension { #name : 'KeyNotFound' }

{ #category : '*MCP-IDE' }
KeyNotFound >> mcpAddToolErrorDetailsTo: aDictionary [
	"For a method a class does not define, as Foo >> #bar raises: the superclass it inherits the method from, or else the selectors that resemble it."

	| class suggestions |
	class := (self mcpMethodLookupContext ifNil: [ ^ aDictionary ]) receiver.
	(class lookupSelector: self key) ifNotNil: [ :method |
			aDictionary at: #note put: ('{1} inherits {2} from {3}. lookupSelector: finds inherited methods too.' format: {
						 class name.
						 self key.
						 method methodClass name }).
			^ aDictionary ].
	aDictionary at: #note put: ('{1} has no method {2}.' format: {
				 class name.
				 self key }).
	suggestions := MCPSelectorSuggestion selectorsLike: self key understoodBy: class.
	suggestions ifNotEmpty: [ aDictionary at: #suggestedSelectors put: suggestions ].
	^ aDictionary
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
KeyNotFound >> mcpSignalerContext [
	"A method that is not there is described from the class asked for it: the frames of its method dictionary say nothing more."

	^ self mcpMethodLookupContext ifNil: [ super mcpSignalerContext ]
]
