"
DTO describing one method rewrite change.
It records the affected method identity and, when requested, the before and after source strings returned by the rewriter.
"
Class {
	#name : 'MCPMethodRewriteChangeInfo',
	#superclass : 'Object',
	#instVars : [
		'className',
		'classSide',
		'selector',
		'oldSource',
		'newSource',
		'includeSources'
	],
	#category : 'MCP-IDE-DTOs',
	#package : 'MCP-IDE',
	#tag : 'DTOs'
}

{ #category : 'instance creation' }
MCPMethodRewriteChangeInfo class >> fromChange: aChange includeSources: aBoolean [

	^ self new initializeFromChange: aChange includeSources: aBoolean
]

{ #category : 'converting' }
MCPMethodRewriteChangeInfo >> asDictionary [
	"The method, and the sources when asked for. A rewrite moves no method out of its package or protocol, so neither is named."

	| data |
	data := {
		        (#class -> self className).
		        (#side -> (self classSide
			          ifTrue: [ 'class' ]
			          ifFalse: [ 'instance' ])).
		        (#selector -> self selector) } asDictionary.
	self includeSources ifTrue: [
			data at: #oldSource put: self oldSource.
			data at: #newSource put: self newSource ].
	^ data
]

{ #category : 'introspection' }
MCPMethodRewriteChangeInfo >> className [

	^ className
]

{ #category : 'accessing' }
MCPMethodRewriteChangeInfo >> classSide [

	^ classSide = true
]

{ #category : 'accessing' }
MCPMethodRewriteChangeInfo >> includeSources [

	^ includeSources ~= false
]

{ #category : 'initialization' }
MCPMethodRewriteChangeInfo >> initializeFromChange: aChange includeSources: aBoolean [

	| behavior |
	behavior := aChange changeClass.
	selector := aChange selector asString.
	classSide := behavior isMeta.
	className := behavior instanceSide name asString.
	oldSource := (behavior compiledMethodAt: aChange selector ifAbsent: [ nil ])
		             ifNil: [ '' ]
		             ifNotNil: [ :compiledMethod | compiledMethod sourceCode ifNil: [ '' ] ].
	newSource := aChange source ifNil: [ '' ].
	includeSources := aBoolean
]

{ #category : 'accessing' }
MCPMethodRewriteChangeInfo >> newSource [

	^ newSource ifNil: [ '' ]
]

{ #category : 'accessing' }
MCPMethodRewriteChangeInfo >> oldSource [

	^ oldSource ifNil: [ '' ]
]

{ #category : 'accessing' }
MCPMethodRewriteChangeInfo >> selector [

	^ selector
]
