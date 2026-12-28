"
I rewrite each place of one method once, for rules whose replacement holds their match. For example, `@a foo to [ `@a foo ] value makes [ [ x foo ] value foo ] value of x foo foo.

I go through the tree myself. The engine's rewriter does not look inside the code a pattern variable stands for, unless the variable has two backquotes. It then never ends for a pattern that is one variable, since that variable stands for the whole match, and it goes through the receiver of a cascade once for each message. I keep what became of each node, so none is rewritten twice.

A cascade holds messages to one receiver. I rewrite one of its messages when the replacement is such a message too, as for `@r show: `@a to `@r show: `@a asString. I leave the message otherwise, and hasLeftCascade says so.

I am used once: rewrite: takes the tree of the method, which I change in place.
"
Class {
	#name : 'MCPEachPlaceRewriter',
	#superclass : 'Object',
	#instVars : [
		'rules',
		'repeating',
		'rewritten',
		'hasChanged',
		'hasLeftCascade',
		'producedSize',
		'sizeLimit',
		'growthBlock'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPEachPlaceRewriter class >> rules: someRuleSpecs repeating: someRepeatingSpecs [

	^ self new setRules: someRuleSpecs repeating: someRepeatingSpecs
]

{ #category : 'testing' }
MCPEachPlaceRewriter >> canPut: aReplacement for: aNode in: aContext by: aRule [
	"A cascade holds nothing but messages to its receiver."

	| newNode |
	(self isInCascade: aNode) ifFalse: [ ^ true ].
	newNode := aReplacement value: aNode value: aContext.
	((newNode isMessage or: [ newNode isCascade ]) and: [ newNode receiver = aNode receiver ]) ifTrue: [ ^ true ].
	(repeating includes: aRule) ifTrue: [ hasLeftCascade := true ].
	^ false
]

{ #category : 'accessing' }
MCPEachPlaceRewriter >> hasChanged [

	^ hasChanged
]

{ #category : 'accessing' }
MCPEachPlaceRewriter >> hasLeftCascade [
	"Whether a repeating rule matched a message of a cascade that could not hold the replacement."

	^ hasLeftCascade
]

{ #category : 'testing' }
MCPEachPlaceRewriter >> is: aMatcher aPatternFor: aNode [
	"A pattern that is one variable matches any node, but an expression cannot take the place of a method or of its statements, and only a statement can take that of a return."

	aMatcher isVariable ifFalse: [ ^ true ].
	aNode isReturn ifTrue: [ ^ aMatcher isPatternNode and: [ aMatcher isStatement ] ].
	^ (aNode isMethod or: [ aNode isSequence ]) not
]

{ #category : 'testing' }
MCPEachPlaceRewriter >> isInCascade: aNode [

	^ aNode isMessage and: [ aNode parent isNotNil and: [ aNode parent isCascade ] ]
]

{ #category : 'testing' }
MCPEachPlaceRewriter >> isPlace: aNode [
	"The variable that a method, a block or a sequence declares, or that an assignment sets, is a name. A pragma holds literals. None of them can become another expression, and neither can super."

	| parent |
	aNode isPragma ifTrue: [ ^ false ].
	aNode isVariable ifFalse: [ ^ true ].
	aNode name = 'super' ifTrue: [ ^ false ].
	parent := aNode parent ifNil: [ ^ true ].
	(parent isMethod or: [ parent isBlock ]) ifTrue: [ ^ (parent arguments identityIncludes: aNode) not ].
	parent isSequence ifTrue: [ ^ (parent temporaries identityIncludes: aNode) not ].
	^ (parent isAssignment and: [ parent variable == aNode ]) not
]

{ #category : 'private' }
MCPEachPlaceRewriter >> replace: aNode in: aContext by: aReplacement [

	| newNode |
	aContext keys do: [ :key |
		key isString ifFalse: [ aContext at: key put: (self rewriteValue: (aContext at: key) matchedIn: aNode) ] ].
	newNode := aReplacement value: aNode value: aContext.
	newNode nodesDo: [ :each | producedSize := producedSize + 1 ].
	producedSize > sizeLimit ifTrue: [ growthBlock value ].
	newNode copyCommentsFrom: aNode.
	aNode replaceMethodSource: newNode.
	hasChanged := true.
	^ newNode
]

{ #category : 'private' }
MCPEachPlaceRewriter >> replacerFor: aNode [
	"A block that answers what the first rule that matches aNode puts in its place, or nil when none does."

	rules do: [ :rule |
			rule rewritesDo: [ :matcher :replacement |
					| context |
					context := SmallDictionary new.
					((self is: matcher aPatternFor: aNode) and: [
							 (matcher match: aNode inContext: context) and: [
									 self
										 canPut: replacement
										 for: aNode
										 in: context
										 by: rule ] ]) ifTrue: [ ^ [ self replace: aNode in: context by: replacement ] ] ] ].
	^ nil
]

{ #category : 'rewriting' }
MCPEachPlaceRewriter >> rewrite: aNode [
	"Answer what takes the place of aNode: a new node, or aNode itself, in which the places are rewritten."

	^ rewritten at: aNode ifAbsentPut: [
			  (self isPlace: aNode)
				  ifTrue: [ (self replacerFor: aNode) ifNil: [ self rewriteInside: aNode ] ifNotNil: [ :replacer | replacer value ] ]
				  ifFalse: [ aNode ] ]
]

{ #category : 'private' }
MCPEachPlaceRewriter >> rewriteArgumentsOf: aMessage [

	aMessage arguments: (aMessage arguments collect: [ :each | self rewrite: each ]).
	^ aMessage
]

{ #category : 'private' }
MCPEachPlaceRewriter >> rewriteInside: aNode [

	aNode isCascade ifTrue: [ ^ self rewriteInsideCascade: aNode ].
	"The elements of a literal array are literals, not code."
	aNode isLiteralNode ifTrue: [ ^ aNode ].
	aNode children do: [ :each |
			| newNode |
			newNode := self rewrite: each.
			newNode == each ifFalse: [ aNode replaceNode: each withNode: newNode ] ].
	^ aNode
]

{ #category : 'private' }
MCPEachPlaceRewriter >> rewriteInsideCascade: aCascade [
	"The messages share the receiver, so they are all matched before it changes, and they all get the new one."

	| messages receiver replacers |
	replacers := aCascade messages collect: [ :each | self replacerFor: each ].
	receiver := self rewrite: aCascade receiver.
	messages := OrderedCollection new.
	aCascade messages with: replacers do: [ :message :replacer |
			| newNode |
			newNode := replacer ifNil: [ self rewriteArgumentsOf: message ] ifNotNil: [ replacer value ].
			newNode isCascade
				ifTrue: [ messages addAll: newNode messages ]
				ifFalse: [ messages add: newNode ] ].
	messages do: [ :each | each receiver: receiver ].
	aCascade messages: messages.
	^ aCascade
]

{ #category : 'private' }
MCPEachPlaceRewriter >> rewriteValue: aValue matchedIn: aNode [
	"What takes the place of the code a pattern variable stands for. A pattern that is one variable stands for the whole match, where the places left are those inside it."

	aValue isCollection ifTrue: [ ^ aValue collect: [ :each | self rewriteValue: each matchedIn: aNode ] ].
	aValue == aNode ifTrue: [ ^ self rewriteInside: aNode ].
	(self isInCascade: aValue) ifTrue: [ ^ self rewriteArgumentsOf: aValue ].
	^ self rewrite: aValue
]

{ #category : 'initialization' }
MCPEachPlaceRewriter >> setRules: someRuleSpecs repeating: someRepeatingSpecs [

	rules := someRuleSpecs.
	repeating := someRepeatingSpecs.
	rewritten := IdentityDictionary new.
	hasChanged := hasLeftCascade := false.
	producedSize := 0.
	sizeLimit := SmallInteger maxVal.
	growthBlock := [ ]
]

{ #category : 'initialization' }
MCPEachPlaceRewriter >> whenProducingMoreThan: aNumber do: aBlock [
	"A replacement that holds its match twice doubles what it produces at each place inside another one. Evaluate aBlock, which does not return here, once the replacements have more nodes than aNumber."

	sizeLimit := aNumber.
	growthBlock := aBlock
]
