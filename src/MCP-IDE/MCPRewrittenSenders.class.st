"
I know the methods Pharo rewrote by itself. A deprecated method can carry a rule for its senders, and Pharo then changes the method that sent it, while the code runs. Nobody asked for that change, and an export writes it with the others, so the tools that write a repository name these methods.

A tool call keeps Pharo from doing this, but code a person runs, or that a call left running before Pharo 13, may still do it. So I look at every method that changes, by whatever means, and keep the ones that a deprecation changed. A method that has changed again since is no longer Pharo's, and I drop it.

	MCPRewrittenSenders warningsForPackagesNamed: #( 'MyPackage' )
"
Class {
	#name : 'MCPRewrittenSenders',
	#superclass : 'Object',
	#classInstVars : [
		'rewrittenMethods'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'class initialization' }
MCPRewrittenSenders class >> initialize [

	self subscribe
]

{ #category : 'testing' }
MCPRewrittenSenders class >> isRewriting [
	"Whether a deprecation is rewriting its sender now. Pharo announces the change of a method in the process that makes it, so that the deprecation is on its stack."

	^ (thisContext findContextSuchThat: [ :each | each selector == #transform and: [ each receiver isKindOf: self rewritingClass ] ])
		  isNotNil
]

{ #category : 'event handling' }
MCPRewrittenSenders class >> methodModified: aMethodModified [

	self isRewriting ifTrue: [ rewrittenMethods := self rewrittenMethods copyWith: aMethodModified newMethod ]
]

{ #category : 'private' }
MCPRewrittenSenders class >> rewritingClass [
	"The class of the deprecations that rewrite, which is Deprecation itself before Pharo 13."

	^ self environment at: #AutomaticRewriting ifAbsent: [ Deprecation ]
]

{ #category : 'accessing' }
MCPRewrittenSenders class >> rewrittenMethods [
	"The methods that still are as Pharo rewrote them. A class that is removed keeps its methods."

	^ rewrittenMethods := (rewrittenMethods ifNil: [ #(  ) ]) select: [ :each |
		                      each isInstalled and: [ each methodClass isObsolete not ] ]
]

{ #category : 'accessing' }
MCPRewrittenSenders class >> rewrittenMethodsOfPackagesNamed: packageNames [

	^ self rewrittenMethods select: [ :each | packageNames includes: (MCPCompiledMethodInfo fromMethod: each) packageName ]
]

{ #category : 'class initialization' }
MCPRewrittenSenders class >> subscribe [

	SystemAnnouncer uniqueInstance unsubscribe: self.
	SystemAnnouncer uniqueInstance weak when: MethodModified send: #methodModified: to: self
]

{ #category : 'reporting' }
MCPRewrittenSenders class >> warningsForPackagesNamed: packageNames [
	"What the caller reads of the methods Pharo rewrote in these packages: none, or one warning that names them all."

	| names |
	names := (self rewrittenMethodsOfPackagesNamed: packageNames) collect: [ :each | each printString ] as: Set.
	names ifEmpty: [ ^ #(  ) ].
	^ { ('Pharo itself rewrote {1}, because the code sent a deprecated name while it ran. method_restore puts a method back as it was.'
		   format: { (', ' join: names asArray sort) }) }
]

{ #category : 'reporting' }
MCPRewrittenSenders class >> warningsForWrittenPackagesNamed: packageNames [
	"As warningsForPackagesNamed:, for packages that a repository now holds as the image does. The caller has read of these methods then, and the next export says nothing of them."

	| reported warnings |
	reported := self rewrittenMethodsOfPackagesNamed: packageNames.
	warnings := self warningsForPackagesNamed: packageNames.
	rewrittenMethods := self rewrittenMethods reject: [ :each | reported includes: each ].
	^ warnings
]
