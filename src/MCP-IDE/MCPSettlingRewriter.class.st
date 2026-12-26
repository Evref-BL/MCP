"
I apply the rules again until no match remains. For example, the string concatenation rule absorbs one operand at a time.

I reparse the exact source of each pass in the original class so the next pass can read bindings. An unchanged source or a return to a previous source cannot settle. I refuse the request before it applies any changes. The pass limit also bounds rewrites that keep growing.

RBTransformationRule uses my last tree to build the changes and check for recursion.
"
Class {
	#name : 'MCPSettlingRewriter',
	#superclass : 'Object',
	#instVars : [
		'rewriter',
		'tree'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPSettlingRewriter class >> on: aRewriter [

	^ self new setRewriter: aRewriter
]

{ #category : 'accessing' }
MCPSettlingRewriter >> canMatchMethod: aMethod [

	^ rewriter canMatchMethod: aMethod
]

{ #category : 'rewriting' }
MCPSettlingRewriter >> executeTree: aMethodNode [
	"A match alone is not progress. Compare the exact source the next pass will parse, before any changes reach the image."

	| current passes seen source |
	"A copy of a cached method tree can share its list of source replacements. Start with a fresh parse so a preview cannot affect the next call."
	tree := aMethodNode.
	source := aMethodNode source.
	passes := 0.
	seen := Set new.
	[
		current := aMethodNode methodClass compiler
			           source: source;
			           parse.
		rewriter executeTree: current ] whileTrue: [
			passes = self passLimit ifTrue: [ self refuse: aMethodNode after: passes because: #passLimit ].
			passes := passes + 1.
			tree := rewriter tree.
			source := tree newSource.
			source = current source ifTrue: [ self refuse: aMethodNode after: passes because: #unchangedSource ].
			seen add: current source.
			(seen includes: source) ifTrue: [ self refuse: aMethodNode after: passes because: #cycle ] ].
	^ passes > 0
]

{ #category : 'rewriting' }
MCPSettlingRewriter >> explanationFor: reason [

	reason = #unchangedSource ifTrue: [
		^ 'matched without changing the source. Check for identical patterns or redundant parentheses' ].
	reason = #cycle ifTrue: [ ^ 'returned to an earlier source. Check for rules that undo each other' ].
	^ 'still matches at the pass limit. Check for a replacement that contains its match'
]

{ #category : 'accessing' }
MCPSettlingRewriter >> passLimit [

	^ 100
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

{ #category : 'initialization' }
MCPSettlingRewriter >> setRewriter: aRewriter [

	rewriter := aRewriter
]

{ #category : 'accessing' }
MCPSettlingRewriter >> tree [
	"The tree the last pass that changed anything produced."

	^ tree
]
