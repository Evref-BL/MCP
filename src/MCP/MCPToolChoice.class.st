"
A user's choice of tools, the tools section of their configuration (MCPUserConfiguration). Besides the tools it removes, which servers that discover their tools leave out of the catalog, it moves tools across the advertising defaults: the tools it advertises, which servers show in tools/list though their default is to be discovered, and those it unadvertises, which servers leave to discovery though their default is to be listed. It adds no tool, since loading a package is what adds one.

It changes the defaults only, so a server keeps what its code chose: the tools it adds or gives as a class or an instance, and the advertising it sets. A name in both advertising lists keeps its default. * names every tool, those loaded after the server started too; in the advertising lists a name written out wins over it.
"
Class {
	#name : 'MCPToolChoice',
	#superclass : 'MCPCatalogChoice',
	#instVars : [
		'advertised',
		'unadvertised'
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

{ #category : 'deprecated' }
MCPToolChoice class >> of: someUserSettings [

	self
		deprecated: 'The choice of tools is a section of the user''s configuration'
		transformWith: '`@receiver of: `@settings' -> '(MCPUserConfiguration of: `@settings) tools'.
	^ (MCPUserConfiguration of: someUserSettings) tools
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

{ #category : 'initialization' }
MCPToolChoice >> initialize [

	super initialize.
	advertised := Set new.
	unadvertised := Set new
]

{ #category : 'initialization' }
MCPToolChoice >> setAdvertised: someNames unadvertised: otherNames removed: removedNames [

	self setRemoved: removedNames added: #(  ).
	advertised := someNames collect: [ :each | each asString ] as: Set.
	unadvertised := otherNames collect: [ :each | each asString ] as: Set
]
