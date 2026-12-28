"
I apply the rules again until no match remains. For example, the string concatenation rule absorbs one operand at a time.

I reparse the exact source of each pass in the original class so the next pass can read bindings. An unchanged source or a return to a previous source cannot settle. I refuse the request before it applies any changes. The pass limit also bounds rewrites that keep growing.

A rule can put its match in its own replacement, as one that wraps `@a foo as [ `@a foo ] onErrorDo: [ nil ]. It would never settle, so I start the method again: an MCPEachPlaceRewriter rewrites each place its source holds once, then I let the other rules settle. Another rule can still absorb what such a rule leaves, so I give them a few passes first. I keep the methods in which a cascade could not hold a replacement, for the caller to name.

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
		'methodsWithCascades',
		'hasRepeated'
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
	reason = #size ifTrue: [ ^ 'grows past the size limit. Check for a replacement that holds its match more than once' ].
	^ 'still matches at the pass limit. Check for rules that keep matching what they or other rules produce'
]

{ #category : 'accessing' }
MCPSettlingRewriter >> methodsWithCascades [
	"The class and the selector of each method in which a message of a cascade was left alone."

	^ methodsWithCascades asSet
]

{ #category : 'private' }
MCPSettlingRewriter >> mustRewriteOnce: someRules after: aNumber atLimit: aBoolean [
	"Whether a rule whose replacement holds its match keeps the others from settling, after it matched in aNumber of passes. Alone, it never settles, unless a condition stops it. Another rule can still absorb what it leaves. What it leaves looks the same after a few passes to a pattern of a few nodes, so the size of the other patterns says how many passes to wait."

	| repeatingRules |
	repeatingRules := someRules select: [ :each | repeating includes: each ].
	repeatingRules ifEmpty: [ ^ false ].
	aBoolean ifTrue: [ ^ true ].
	(repeatingRules anySatisfy: [ :each | each isConditional ]) ifTrue: [ ^ false ].
	^ aNumber > (someRules inject: 0 into: [ :sum :each |
			   (repeating includes: each)
				   ifTrue: [ sum ]
				   ifFalse: [ sum + (self patternSizeOf: each) ] ])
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
MCPSettlingRewriter >> patternSizeOf: aRule [
	"The number of nodes in the largest pattern of the rule."

	| largest |
	largest := 0.
	aRule rewritesDo: [ :matcher :replacement |
			| size |
			size := 0.
			matcher nodesDo: [ :each | size := size + 1 ].
			largest := largest max: size ].
	^ largest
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
	onceRewriter := MCPEachPlaceRewriter rules: rules repeating: repeating.
	onceRewriter whenProducingMoreThan: (self sizeLimitFor: aMethodNode) do: [ self refuse: aMethodNode after: 1 because: #size ].
	tree := onceRewriter rewrite: (self parse: aMethodNode source of: aMethodNode).
	onceRewriter hasLeftCascade ifTrue: [ methodsWithCascades add: aMethodNode methodClass -> aMethodNode selector ].
	changed := onceRewriter hasChanged.
	changed ifFalse: [ tree := aMethodNode ].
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
	someRules do: [ :each |
			each addToRewriter: parseTreeRewriter whenRepeating: [ :rule |
					repeating add: rule.
					hasRepeated := true ] ].
	^ parseTreeRewriter
]

{ #category : 'initialization' }
MCPSettlingRewriter >> setRules: someRuleSpecs [

	rules := someRuleSpecs.
	repeating := IdentitySet new.
	hasRepeated := false.
	methodsWithCascades := OrderedCollection new.
	rewriter := self rewriterFor: rules
]

{ #category : 'rewriting' }
MCPSettlingRewriter >> settle: aSource of: aMethodNode with: someRules by: aRewriter [
	"Rewrite until nothing matches, and answer whether anything did. A match alone is not progress. Compare the exact source the next pass will parse, before any changes reach the image."

	| current passes repeatingPasses seen source |
	"A copy of a cached method tree can share its list of source replacements. Start with a fresh parse so a preview cannot affect the next call."
	source := aSource.
	passes := repeatingPasses := 0.
	seen := Set new.
	[
		hasRepeated := false.
		current := self parse: source of: aMethodNode.
		aRewriter executeTree: current ] whileTrue: [
			| isAtLimit |
			hasRepeated ifTrue: [ repeatingPasses := repeatingPasses + 1 ].
			isAtLimit := passes = self passLimit or: [ source size > (self sizeLimitFor: aMethodNode) ].
			(self mustRewriteOnce: someRules after: repeatingPasses atLimit: isAtLimit) ifTrue: [
				^ self rewriteEachPlaceOnceIn: aMethodNode ].
			isAtLimit ifTrue: [ self refuse: aMethodNode after: passes because: #passLimit ].
			passes := passes + 1.
			tree := aRewriter tree.
			source := tree newSource.
			source = current source ifTrue: [
					hasRepeated ifTrue: [ ^ self rewriteEachPlaceOnceIn: aMethodNode ].
					self refuse: aMethodNode after: passes because: #unchangedSource ].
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
