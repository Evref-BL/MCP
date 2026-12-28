"
A rewrite rule the caller wrote out, as method_rewrite's rules gives it.

It holds one Smalltalk AST rewrite pattern pair and adds it to the rewriter the command applies. A rule named by its class instead is an MCPMethodRewriteNamedRuleSpec.

I also know whether my replacement repeats my match, so that applying me again would never end. For example, a rule that wraps `@a foo as [ `@a foo ] value repeats it, and one that moves the parentheses of `@a , (`@b , `@c) does not: whether that one matches again depends on the code.
"
Class {
	#name : 'MCPMethodRewriteRuleSpec',
	#superclass : 'Object',
	#instVars : [
		'name',
		'match',
		'replacement',
		'isForMethod',
		'ruleIndex',
		'matchTree',
		'replacementTree'
	],
	#category : 'MCP-IDE-Specs',
	#package : 'MCP-IDE',
	#tag : 'Specs'
}

{ #category : 'instance creation' }
MCPMethodRewriteRuleSpec class >> fromDictionary: aDictionary request: request index: index [

	^ self new initializeFromDictionary: aDictionary request: request index: index
]

{ #category : 'rewriting' }
MCPMethodRewriteRuleSpec >> addToRewriter: aRewriter [

	self addToRewriter: aRewriter whenRepeating: [ :rule |  ]
]

{ #category : 'rewriting' }
MCPMethodRewriteRuleSpec >> addToRewriter: aRewriter whenRepeating: aBlock [
	"Add my patterns, and evaluate aBlock with me each time they match code that my replacement holds again."

	| condition |
	condition := [ :node |
		             (self repeatsItsMatchIn: aRewriter context) ifTrue: [ aBlock value: self ].
		             true ].
	self isForMethod
		ifTrue: [ aRewriter replaceMethod: self match with: self replacement when: condition ]
		ifFalse: [ aRewriter replace: self match with: self replacement when: condition ]
]

{ #category : 'converting' }
MCPMethodRewriteRuleSpec >> asDictionary [

	^ {
		  (#ruleIndex -> self ruleIndex).
		  (#name -> self name).
		  (#match -> self match).
		  (#replacement -> self replacement).
		  (#isForMethod -> self isForMethod) } asDictionary
]

{ #category : 'converting' }
MCPMethodRewriteRuleSpec >> diagnosticDetails [

	^ {
		  (#ruleIndex -> self ruleIndex).
		  (#ruleName -> self name).
		  (#match -> self match).
		  (#replacement -> self replacement).
		  (#isForMethod -> self isForMethod) } asDictionary
]

{ #category : 'initialization' }
MCPMethodRewriteRuleSpec >> initializeFromDictionary: aDictionary request: request index: index [

	ruleIndex := index.
	name := request stringArgumentNamed: 'name' in: aDictionary default: 'rule-' , index asString.
	match := request stringArgumentNamed: 'match' in: aDictionary.
	replacement := request stringArgumentNamed: 'replacement' in: aDictionary.
	isForMethod := request booleanArgumentOrDefaultNamed: 'isForMethod' in: aDictionary.
	self validateAtIndex: index
]

{ #category : 'testing' }
MCPMethodRewriteRuleSpec >> isConditional [
	"Whether a block in my patterns decides what they match or become."

	{
		self matchTree.
		self replacementTree } do: [ :tree | tree nodesDo: [ :node | (node isPatternNode and: [ node isBlock ]) ifTrue: [ ^ true ] ] ].
	^ false
]

{ #category : 'accessing' }
MCPMethodRewriteRuleSpec >> isForMethod [

	^ isForMethod = true
]

{ #category : 'accessing' }
MCPMethodRewriteRuleSpec >> match [

	^ match
]

{ #category : 'accessing' }
MCPMethodRewriteRuleSpec >> matchTree [

	matchTree ifNil: [ self parsePatterns ].
	^ matchTree
]

{ #category : 'accessing' }
MCPMethodRewriteRuleSpec >> name [

	^ name
]

{ #category : 'private' }
MCPMethodRewriteRuleSpec >> parsePattern: aString [

	^ self isForMethod
		  ifTrue: [ OCParser parseRewriteMethod: aString ]
		  ifFalse: [ OCParser parseRewriteExpression: aString ]
]

{ #category : 'private' }
MCPMethodRewriteRuleSpec >> parsePatterns [
	"When only one pattern is a sequence of statements, the other is read as a sequence of one, as the rewriter reads them."

	| matched replaced |
	matched := self parsePattern: self match.
	replaced := self parsePattern: self replacement.
	(matched isSequence and: [ replaced isSequence not ]) ifTrue: [ replaced := matched class statements: { replaced } ].
	(replaced isSequence and: [ matched isSequence not ]) ifTrue: [ matched := replaced class statements: { matched } ].
	matchTree := matched.
	replacementTree := replaced
]

{ #category : 'testing' }
MCPMethodRewriteRuleSpec >> repeatsItsMatchIn: aContext [
	"Whether my replacement of the match that aContext describes matches again whatever the code around it is. Stand-ins that no pattern but a variable of their kind matches take the place of the code the variables stand for, so a match in the replacement comes from the pattern itself. A pattern block can ask that code anything, so it is given the code itself. A replacement equal to the match changes nothing, which is refused as such."

	| copy index values |
	self replacementTree = self matchTree ifTrue: [ ^ false ].
	values := aContext copy.
	index := 0.
	self isConditional ifFalse: [
			aContext keysAndValuesDo: [ :key :value |
					index := index + 1.
					values at: key put: (self standInFor: value at: key named: 'mcpStandIn' , index printString) ] ].
	copy := self replacementTree copyInContext: values.
	copy nodesDo: [ :node | (self matchTree match: node inContext: SmallDictionary new) ifTrue: [ ^ true ] ].
	^ false
]

{ #category : 'accessing' }
MCPMethodRewriteRuleSpec >> replacement [

	^ replacement
]

{ #category : 'accessing' }
MCPMethodRewriteRuleSpec >> replacementTree [

	replacementTree ifNil: [ self parsePatterns ].
	^ replacementTree
]

{ #category : 'rewriting' }
MCPMethodRewriteRuleSpec >> rewritesDo: aBlock [
	"Evaluate aBlock with the tree I match, and with what answers the replacement of a node from that node and what the pattern variables stand for."

	aBlock value: self matchTree value: [ :node :context | self replacementTree copyInContext: context ]
]

{ #category : 'accessing' }
MCPMethodRewriteRuleSpec >> ruleIndex [

	^ ruleIndex
]

{ #category : 'validating' }
MCPMethodRewriteRuleSpec >> signalInvalidPatternError: anError [

	| details |
	details := self diagnosticDetails.
	details at: #backendErrorClass put: anError class name asString.
	details at: #backendMessage put: anError mcpMessageText.
	MCPCommandError
		signalErrorCode: #RewriteRuleInvalidPattern
		message: (String streamContents: [ :stream |
				 stream << 'Rewrite rule ' << self ruleIndex asString << ' has an invalid pattern. ' << anError mcpMessageText ])
		details: details
]

{ #category : 'private' }
MCPMethodRewriteRuleSpec >> standInFor: aValue at: aKey named: aName [
	"What takes the place of aValue, the code a pattern variable stands for: a literal, a variable, or, for any expression, a pragma, which is a node no expression pattern names. The other keys of a match are selectors and the messages of a cascade, which stay as they are."

	| count |
	(aKey isString or: [ aKey isVariable not ]) ifTrue: [ ^ aValue ].
	aKey isLiteralNode ifTrue: [ ^ OCParser parseExpression: '#' , aName ].
	(aKey isAnything or: [ aKey isStatement ]) ifFalse: [ ^ OCParser parseExpression: aName ].
	count := 0.
	^ aValue collect: [ :each |
			  count := count + 1.
			  (OCParser parseMethod: ('standIn <{1}x{2}>' format: {
						    aName.
						    count })) pragmas first ]
]

{ #category : 'validating' }
MCPMethodRewriteRuleSpec >> validateAtIndex: index [

	match ifNil: [
			MCPCommandError
				signalErrorCode: #RewriteRuleMissingLhs
				message: (String streamContents: [ :stream | stream << 'Rewrite rule ' << index asString << ' is missing match.' ])
				details: self diagnosticDetails ].
	replacement ifNil: [
			MCPCommandError
				signalErrorCode: #RewriteRuleMissingRhs
				message: (String streamContents: [ :stream | stream << 'Rewrite rule ' << index asString << ' is missing replacement.' ])
				details: self diagnosticDetails ]
]
