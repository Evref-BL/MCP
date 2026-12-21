"
A user's choice of tools, which changes MCP's defaults: the tools it removes, which servers that discover their tools leave out of the catalog, the tools it advertises, which servers show in tools/list though their default is to be discovered, and those it unadvertises, which servers leave to discovery though their default is to be listed. It changes the defaults only, so a server keeps what its code chose: the tools it adds or gives as a class or an instance, and the advertising it sets.

Read from tools.json in MCP's folder of the user's configuration (MCPUserSettings), as
{ ""remove"": [ ""evaluate"" ], ""advertise"": [ ""test_coverage_run"" ], ""unadvertise"": [ ""critique_run"" ] }
A name no tool has changes nothing, and a name in both advertising lists keeps its default. * names every tool, those loaded after the server started too. In the advertising lists a name written out wins over it, so { ""advertise"": ""*"", ""unadvertise"": [ ""critique_run"" ] } lists every tool but one; { ""remove"": ""*"" } leaves a server only the tools its code chose.
"
Class {
	#name : 'MCPToolChoice',
	#superclass : 'Object',
	#instVars : [
		'advertised',
		'unadvertised',
		'removed'
	],
	#category : 'MCP-Registries',
	#package : 'MCP',
	#tag : 'Registries'
}

{ #category : 'instance creation' }
MCPToolChoice class >> advertise: someNames unadvertise: otherNames [

	^ self advertise: someNames unadvertise: otherNames remove: #(  )
]

{ #category : 'instance creation' }
MCPToolChoice class >> advertise: someNames unadvertise: otherNames remove: removedNames [

	^ self new setAdvertised: someNames unadvertised: otherNames removed: removedNames
]

{ #category : 'private' }
MCPToolChoice class >> namesIn: aValue [
	"The tool names a list gives, or the one a lone name is; anything else gives none."

	| values |
	values := aValue isString
		          ifTrue: [ { aValue } ]
		          ifFalse: [
				          (aValue isKindOf: SequenceableCollection)
					          ifTrue: [ aValue ]
					          ifFalse: [ #(  ) ] ].
	^ (values select: [ :each | each isString ] thenCollect: [ :each | each trimBoth ]) reject: [ :each | each isEmpty ]
]

{ #category : 'instance creation' }
MCPToolChoice class >> none [
	"The choice of a user who made none: every tool keeps its default."

	^ self advertise: #(  ) unadvertise: #(  )
]

{ #category : 'instance creation' }
MCPToolChoice class >> of: someUserSettings [
	"The choice the user's tools.json gives, or none when there is no such file or it gives no list of names: a user's file never stops a server."

	| json |
	json := [ STONJSON fromString: ((someUserSettings textOfFileNamed: 'tools.json') ifNil: [ ^ self none ]) ]
		        on: Error
		        do: [ :error | ^ self none ].
	json isDictionary ifFalse: [ ^ self none ].
	^ self
		  advertise: (self namesIn: (json at: 'advertise' ifAbsent: [ nil ]))
		  unadvertise: (self namesIn: (json at: 'unadvertise' ifAbsent: [ nil ]))
		  remove: (self namesIn: (json at: 'remove' ifAbsent: [ nil ]))
]

{ #category : 'testing' }
MCPToolChoice >> advertisesToolNamed: aName byDefault: aBoolean [
	"Whether a server that leaves advertising to the defaults lists this tool, whose default is aBoolean. A name written out wins over *, which names every tool; a name, or *, in both lists keeps the default."

	| up down |
	up := advertised includes: aName asString.
	down := unadvertised includes: aName asString.
	up = down ifFalse: [ ^ up ].
	up ifTrue: [ ^ aBoolean ].
	up := advertised includes: '*'.
	down := unadvertised includes: '*'.
	up = down ifTrue: [ ^ aBoolean ].
	^ up
]

{ #category : 'testing' }
MCPToolChoice >> removesToolNamed: aName [
	"Whether a server that discovers its tools leaves this one out of its catalog. * names every tool. A choice made by an earlier MCP, held by a server that kept running while MCP was loaded again, removes none."

	removed ifNil: [ ^ false ].
	^ (removed includes: aName asString) or: [ removed includes: '*' ]
]

{ #category : 'initialization' }
MCPToolChoice >> setAdvertised: someNames unadvertised: otherNames removed: removedNames [

	advertised := someNames collect: [ :each | each asString ] as: Set.
	unadvertised := otherNames collect: [ :each | each asString ] as: Set.
	removed := removedNames collect: [ :each | each asString ] as: Set
]
