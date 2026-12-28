"
I apply the rules again until no match remains. For example, the string concatenation rule absorbs one operand at a time.

I reparse the exact source of each pass in the original class so the next pass can read bindings. An unchanged source or a return to a previous source cannot settle. I refuse the request before it applies any changes. The pass limit also bounds rewrites that keep growing.

A rule can put its match in its own replacement, as one that wraps `@a foo as [ `@a foo ] onErrorDo: [ nil ]. It would never settle, so I start the method again: I rewrite each place its source holds once, those inside another place included, then I let the other rules settle. Such a rule leaves alone a message of a cascade, since its receiver is the whole cascade's: a wrapped x foo cannot be followed by ; bar. I keep these methods for the caller to name.

RBTransformationRule uses my last tree to build the changes and check for recursion.
"
Class {
	#name : 'MCPSettlingRewriter',
	#superclass : 'Object',
	#instVars : [
		'rewriter',
		'tree',
		'rules',
		'repeating',
		'methodsWithCascades'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPSettlingRewriter class >> rules: someRuleSpecs [

	^ self new setRules: someRuleSpecs
]

{ #category : 'accessing' }
MCPSettlingRewriter >> canMatchMethod: aMethod [

	^ rewriter canMatchMethod: aMethod
]

{ #category : 'private' }
MCPSettlingRewriter >> eachPlaceRewriterFor: aMethodNode [
	"A rewriter that goes into the code every pattern variable stands for, so that it finds the places inside another place in one pass. The engine only does so for a variable written with two backquotes."

	| onceRewriter |
	onceRewriter := OCParseTreeRewriter new.
	rules do: [ :rule |
			rule rewritesDo: [ :matcher :replacement |
					| replaceRule |
					self recurseIntoVariablesOf: matcher.
					replaceRule := OCBlockReplaceRule new.
					replaceRule
						searchForTree: matcher
						replaceWith: [ :node |
								| newNode |
								newNode := replacement value: node value: replaceRule context.
								newNode copyCommentsFrom: node.
								newNode ]
						when: [ :node | (self leavesInCascade: node of: aMethodNode rewrittenBy: rule) not ].
					onceRewriter addRule: replaceRule ] ].
	^ onceRewriter
]

{ #category : 'rewriting' }
MCPSettlingRewriter >> executeTree: aMethodNode [

	repeating removeAll.
	tree := aMethodNode.
	^ self
		  settle: aMethodNode source
		  of: aMethodNode
		  with: rules
		  by: rewriter
]

{ #category : 'rewriting' }
MCPSettlingRewriter >> explanationFor: reason [

	reason = #unchangedSource ifTrue: [
		^ 'matched without changing the source. Check for identical patterns or redundant parentheses' ].
	reason = #cycle ifTrue: [ ^ 'returned to an earlier source. Check for rules that undo each other' ].
	^ 'still matches at the pass limit. Check for rules that keep matching what they or other rules produce'
]

{ #category : 'private' }
MCPSettlingRewriter >> leavesInCascade: aNode of: aMethodNode rewrittenBy: aRule [

	((repeating includes: aRule) and: [ aNode parent isNotNil and: [ aNode parent isCascade ] ]) ifFalse: [ ^ false ].
	methodsWithCascades add: aMethodNode methodClass -> aMethodNode selector.
	^ true
]

{ #category : 'accessing' }
MCPSettlingRewriter >> methodsWithCascades [
	"The class and the selector of each method in which a message of a cascade was left alone."

	^ methodsWithCascades asSet
]

{ #category : 'private' }
MCPSettlingRewriter >> mustRewriteOnce: someRules atLimit: aBoolean [
	"Whether a rule whose replacement holds its match keeps the others from settling. Such a rule alone never settles. Another rule can still absorb what it leaves, so several are given the time to settle."

	(aBoolean or: [ someRules size = 1 and: [ someRules first isConditional not ] ]) ifFalse: [ ^ false ].
	^ someRules anySatisfy: [ :each | repeating includes: each ]
]

{ #category : 'private' }
MCPSettlingRewriter >> parse: aSource of: aMethodNode [

	^ aMethodNode methodClass compiler
		  source: aSource;
		  parse
]

{ #category : 'accessing' }
MCPSettlingRewriter >> passLimit [

	^ 100
]

{ #category : 'private' }
MCPSettlingRewriter >> recurseIntoVariablesOf: aPattern [
	"The arguments a block or a method declares are names, not places that hold code."

	aPattern nodesDo: [ :node |
			(node isPatternNode and: [ node isVariable ]) ifTrue: [
					(node parent isNotNil and: [
						 (node parent isBlock or: [ node parent isMethod ]) and: [ node parent arguments includes: node ] ]) ifFalse: [
						node instVarNamed: 'recurseInto' put: true ] ] ]
]

{ #category : 'rewriting' }
MCPSettlingRewriter >> refuse: aMethodNode after: passes because: reason [

	| method |
	method := String streamContents: [ :stream | stream << aMethodNode methodClass name << '>>' << aMethodNode selector ].
	MCPCommandError
		signalErrorCode: #RewriteDoesNotSettle
		message: (String streamContents: [ :stream |
					 (stream << 'The rewrite of ' << method << ' ' << (self explanationFor: reason))
						 << '. Nothing was applied (';
						 print: passes;
						 nextPutAll: (passes = 1
								  ifTrue: [ ' pass).' ]
								  ifFalse: [ ' passes).' ]) ])
		details: {
				(#method -> method).
				(#passes -> passes).
				(#reason -> reason asString) } asDictionary
]

{ #category : 'rewriting' }
MCPSettlingRewriter >> rewriteEachPlaceOnceIn: aMethodNode [
	"Start again from the source of the method and rewrite each place it holds once, then let the rules that can settle do so."

	| changed onceRewriter others source |
	others := rules reject: [ :each | repeating includes: each ].
	onceRewriter := self eachPlaceRewriterFor: aMethodNode.
	changed := onceRewriter executeTree: (self parse: aMethodNode source of: aMethodNode).
	tree := changed
		        ifTrue: [ onceRewriter tree ]
		        ifFalse: [ aMethodNode ].
	source := changed
		          ifTrue: [ tree newSource ]
		          ifFalse: [ aMethodNode source ].
	(changed and: [ tree = aMethodNode ]) ifTrue: [ self refuse: aMethodNode after: 1 because: #unchangedSource ].
	^ (self
		   settle: source
		   of: aMethodNode
		   with: others
		   by: (self rewriterFor: others)) or: [ changed ]
]

{ #category : 'private' }
MCPSettlingRewriter >> rewriterFor: someRules [
	"Every rule adds itself: a pattern pair the caller wrote, or the matchers a named rule already holds."

	| parseTreeRewriter |
	parseTreeRewriter := OCParseTreeRewriter new.
	someRules do: [ :each | each addToRewriter: parseTreeRewriter whenRepeating: [ :rule | repeating add: rule ] ].
	^ parseTreeRewriter
]

{ #category : 'initialization' }
MCPSettlingRewriter >> setRules: someRuleSpecs [

	rules := someRuleSpecs.
	repeating := IdentitySet new.
	methodsWithCascades := OrderedCollection new.
	rewriter := self rewriterFor: rules
]

{ #category : 'rewriting' }
MCPSettlingRewriter >> settle: aSource of: aMethodNode with: someRules by: aRewriter [
	"Rewrite until nothing matches, and answer whether anything did. A match alone is not progress. Compare the exact source the next pass will parse, before any changes reach the image."

	| current passes seen source |
	"A copy of a cached method tree can share its list of source replacements. Start with a fresh parse so a preview cannot affect the next call."
	source := aSource.
	passes := 0.
	seen := Set new.
	[
		current := self parse: source of: aMethodNode.
		aRewriter executeTree: current ] whileTrue: [
			| isAtLimit |
			isAtLimit := passes = self passLimit or: [ source size > (self sizeLimitFor: aMethodNode) ].
			(self mustRewriteOnce: someRules atLimit: isAtLimit) ifTrue: [ ^ self rewriteEachPlaceOnceIn: aMethodNode ].
			isAtLimit ifTrue: [ self refuse: aMethodNode after: passes because: #passLimit ].
			passes := passes + 1.
			tree := aRewriter tree.
			source := tree newSource.
			source = current source ifTrue: [ self refuse: aMethodNode after: passes because: #unchangedSource ].
			seen add: current source.
			(seen includes: source) ifTrue: [ self refuse: aMethodNode after: passes because: #cycle ] ].
	^ passes > 0
]

{ #category : 'accessing' }
MCPSettlingRewriter >> sizeLimitFor: aMethodNode [
	"A replacement that holds its match twice doubles the source at each pass, long before the pass limit."

	^ aMethodNode source size * 100 max: 100000
]

{ #category : 'accessing' }
MCPSettlingRewriter >> tree [
	"The tree the last pass that changed anything produced."

	^ tree
]
