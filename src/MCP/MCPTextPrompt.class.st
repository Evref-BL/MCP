"
A prompt given as data rather than written as a class: a name, an optional title and description, the arguments it takes, and its messages, each a role and a text. In a text, {{argument}} stands for that argument's value. A user's config.json defines prompts this way (MCPUserConfiguration), and code adds one like any other prompt:

	mcp addPrompt: ((MCPTextPrompt named: 'review')
		arguments: { MCPStructurePromptArgument name: 'class' description: nil required: true };
		messages: { 'user' -> 'Review {{class}} and say what you would change.' };
		yourself)

It does not register itself: a registry holds the instances it is given.
"
Class {
	#name : 'MCPTextPrompt',
	#superclass : 'MCPPrompt',
	#instVars : [
		'name',
		'title',
		'description',
		'arguments',
		'messages'
	],
	#category : 'MCP-Prompts',
	#package : 'MCP',
	#tag : 'Prompts'
}

{ #category : 'instance creation' }
MCPTextPrompt class >> named: aName [

	^ self new
		  setName: aName;
		  yourself
]

{ #category : 'metadata' }
MCPTextPrompt class >> promptName [
	"Each instance is a prompt of its own, named when it is made: the class names none."

	^ nil
]

{ #category : 'testing' }
MCPTextPrompt class >> shouldAutoRegister [
	"A prompt made from data: a registry holds the instances it is given, and the class stands for no prompt."

	^ false
]

{ #category : 'metadata' }
MCPTextPrompt >> arguments [

	^ arguments ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTextPrompt >> arguments: someArguments [
	"The arguments, as MCPStructurePromptArgument instances."

	arguments := someArguments
]

{ #category : 'metadata' }
MCPTextPrompt >> description [

	^ description
]

{ #category : 'accessing' }
MCPTextPrompt >> description: aString [

	description := aString
]

{ #category : 'building' }
MCPTextPrompt >> fill: aText with: anArgumentDictionary [
	"aText with each {{argument}} replaced by that argument's value, or by nothing when it was not given. Only this prompt's own arguments are replaced, so other braces stay as written, and a value is never read for placeholders of its own."

	| names start from |
	names := self arguments collect: [ :each | each name ] as: Set.
	start := from := 1.
	^ String streamContents: [ :stream |
			  | open close |
			  [
				  open := aText indexOfSubCollection: '{{' startingAt: from.
				  close := open > 0
					           ifTrue: [ aText indexOfSubCollection: '}}' startingAt: open + 2 ]
					           ifFalse: [ 0 ].
				  close > 0 ] whileTrue: [
					  | argumentName |
					  argumentName := (aText copyFrom: open + 2 to: close - 1) trimBoth.
					  (names includes: argumentName)
						  ifTrue: [
								  stream
									  nextPutAll: (aText copyFrom: start to: open - 1);
									  nextPutAll:
										  ((anArgumentDictionary at: argumentName ifAbsent: [ nil ]) ifNil: [ '' ] ifNotNil: [ :value | value asString ]).
								  start := from := close + 2 ]
						  ifFalse: [ from := open + 1 ] ].
			  stream nextPutAll: (aText copyFrom: start to: aText size) ]
]

{ #category : 'accessing' }
MCPTextPrompt >> messages [
	"The messages, each a role, user or assistant, associated with its text."

	^ messages ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTextPrompt >> messages: someAssociations [

	messages := someAssociations
]

{ #category : 'building' }
MCPTextPrompt >> messagesFor: anArgumentDictionary [

	^ self messages collect: [ :each |
			  MCPStructurePromptMessage
				  role: each key
				  content: (MCPStructureTextContent text: (self fill: each value with: anArgumentDictionary)) ]
]

{ #category : 'metadata' }
MCPTextPrompt >> name [

	^ name
]

{ #category : 'initialization' }
MCPTextPrompt >> setName: aName [

	name := aName
]

{ #category : 'metadata' }
MCPTextPrompt >> title [

	^ title
]

{ #category : 'accessing' }
MCPTextPrompt >> title: aString [

	title := aString
]
