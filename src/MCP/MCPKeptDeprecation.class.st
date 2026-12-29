"
I am what Deprecation new answers while MCPKeptSenders holds a value: a deprecation that always signals before it rewrites the method that sent the deprecated name, so that a handler can prevent that.

Pharo rewrites the method first in two cases: before Pharo 13, and in every version when the deprecated method has its rule in the pragma transform:to:. No handler hears of it then. Turning off the setting of the image is no way out: before Pharo 13, a deprecation with that pragma then sends itself signal and transform without end.

I last only until I signal. I turn into a Deprecation then, or as soon as I know that none of the two cases applies, so that a handler gets an instance of the class it knows. I therefore have no slots of my own.
"
Class {
	#name : 'MCPKeptDeprecation',
	#superclass : 'Deprecation',
	#category : 'MCP-Tools',
	#package : 'MCP',
	#tag : 'Tools'
}

{ #category : 'private' }
MCPKeptDeprecation >> becomeDeprecation [

	Deprecation adoptInstance: self
]

{ #category : 'accessing' }
MCPKeptDeprecation >> context: aContext [
	"The deprecated method is known now, and with it whether Pharo would rewrite before it signals. The settings of deprecations are kept by class from Pharo 13 on, so an ordinary one is a Deprecation from here."

	super context: aContext.
	self rewritesFirst ifFalse: [ self becomeDeprecation ]
]

{ #category : 'testing' }
MCPKeptDeprecation >> rewritesFirst [
	"Before Pharo 13, the rule may still come, and Pharo then sends me transform instead of signal."

	^ MCPKeptSenders rewritingClass == Deprecation or: [ self rulePragma isNotNil ]
]

{ #category : 'private' }
MCPKeptDeprecation >> rulePragma [
	"The pragma of the deprecated method that holds the rule for its senders, or nil."

	^ context compiledCode method pragmaAt: #transform:to:
]

{ #category : 'signaling' }
MCPKeptDeprecation >> signal [
	"Pharo takes the rule from the pragma here, and rewrites at once. I take the rule and signal. From Pharo 13 on, my default action can then still rewrite."

	self takeRuleOfPragma; becomeDeprecation.
	^ self signalIn: thisContext contextTag
]

{ #category : 'private' }
MCPKeptDeprecation >> takeRuleOfPragma [

	self rulePragma ifNotNil: [ :pragma | self rule: pragma arguments first -> pragma arguments second ]
]

{ #category : 'handling' }
MCPKeptDeprecation >> transform [
	"Pharo sends me this before Pharo 13 only, where it would rewrite now. I signal instead, and my text says nothing of a rewrite."

	self condition: [ :deprecation | false ].
	^ self signal
]
