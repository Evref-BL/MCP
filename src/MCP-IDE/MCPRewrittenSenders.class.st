"
I know the methods Pharo rewrote by itself. A deprecated method can carry a rule for its senders, and Pharo then changes the method that sent it, while the code runs. Nobody asked for that change, and an export writes it with the others, so the tools that write a repository name these methods.

A tool call keeps Pharo from doing this, but code that a person runs may still do it, and so may code of a call that asks for it. So I look at every method that changes, by whatever means, and keep the ones that a deprecation changed. A method whose source has changed again since is no longer Pharo's, and I drop it.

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

{ #category : 'event handling' }
MCPRewrittenSenders class >> codeRemoved: anAnnouncement [
	"Reading rewrittenMethods drops the methods removed. A later class of the same name, or a later method, could otherwise be taken for one of them."

	self rewrittenMethods
]

{ #category : 'class initialization' }
MCPRewrittenSenders class >> initialize [

	self subscribe
]

{ #category : 'testing' }
MCPRewrittenSenders class >> isRewriting [
	"Whether a deprecation is rewriting its sender now. Pharo announces the change of a method in the process that makes it, so that the deprecation is on its stack."

	^ (thisContext findContextSuchThat: [ :each | each selector == #transform and: [ each receiver isKindOf: MCPKeptSenders rewritingClass ] ])
		  isNotNil
]

{ #category : 'private' }
MCPRewrittenSenders class >> methodInPlaceOf: aMethod [
	"The method its class has now with the same source, or nil."

	aMethod methodClass isObsolete ifTrue: [ ^ nil ].
	^ aMethod methodClass
		  compiledMethodAt: aMethod selector
		  ifPresent: [ :method | method sourceCode = aMethod sourceCode ifTrue: [ method ] ]
		  ifAbsent: [ nil ]
]

{ #category : 'event handling' }
MCPRewrittenSenders class >> methodModified: aMethodModified [
	"Reading rewrittenMethods drops a method that this change took from Pharo, before a later one can give it the same source again."

	| known |
	known := self rewrittenMethods.
	self isRewriting ifTrue: [ rewrittenMethods := known copyWith: aMethodModified newMethod ]
]

{ #category : 'accessing' }
MCPRewrittenSenders class >> rewrittenMethods [
	"The methods whose source still is as Pharo wrote it. A class that gets a slot compiles its methods again, and has others in their place then. A class that is removed keeps its methods."

	^ rewrittenMethods := (rewrittenMethods ifNil: [ #(  ) ])
		                      collect: [ :each | self methodInPlaceOf: each ]
		                      thenSelect: [ :each | each isNotNil ]
]

{ #category : 'accessing' }
MCPRewrittenSenders class >> rewrittenMethodsOfPackagesNamed: packageNames [

	^ self rewrittenMethods select: [ :each | packageNames includes: (MCPCompiledMethodInfo fromMethod: each) packageName ]
]

{ #category : 'class initialization' }
MCPRewrittenSenders class >> subscribe [

	SystemAnnouncer uniqueInstance unsubscribe: self.
	SystemAnnouncer uniqueInstance weak
		when: MethodModified send: #methodModified: to: self;
		when: MethodRemoved send: #codeRemoved: to: self;
		when: ClassRemoved send: #codeRemoved: to: self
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
