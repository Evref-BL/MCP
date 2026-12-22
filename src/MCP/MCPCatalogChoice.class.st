"
A user's choice for one catalog of a server, as their configuration gives it (MCPUserConfiguration): the names whose entries discovery leaves out, and the entries the user defines, which a server adds. * among the removed names stands for every name.

It changes a server's defaults only: what the server's code chose stays, and a catalog its code built rather than discovered takes nothing from it (MCPRegistry>>choice:).
"
Class {
	#name : 'MCPCatalogChoice',
	#superclass : 'Object',
	#instVars : [
		'added',
		'removed'
	],
	#category : 'MCP-Registries',
	#package : 'MCP',
	#tag : 'Registries'
}

{ #category : 'instance creation' }
MCPCatalogChoice class >> none [
	"The choice of a user who made none: every entry keeps its default."

	^ self new
]

{ #category : 'instance creation' }
MCPCatalogChoice class >> remove: someNames add: someEntries [

	^ self new setRemoved: someNames added: someEntries
]

{ #category : 'accessing' }
MCPCatalogChoice >> added [
	"The entries the user defines, which a server that discovers its entries adds after leaving out the removed ones. A choice made by an earlier MCP, held by a server that kept running while MCP was loaded again, adds none."

	^ added ifNil: [ #(  ) ]
]

{ #category : 'testing' }
MCPCatalogChoice >> advertisesToolNamed: aName byDefault: aBoolean [
	"Whether a server that leaves advertising to the defaults lists this tool, whose default is aBoolean. Only a choice of tools moves the defaults, so a choice for any catalog can be given to a tool registry."

	^ aBoolean
]

{ #category : 'initialization' }
MCPCatalogChoice >> initialize [

	super initialize.
	removed := Set new.
	added := #(  )
]

{ #category : 'testing' }
MCPCatalogChoice >> removes: aName [
	"Whether a server that discovers its entries leaves out the one of that name. * names every entry. A choice made by an earlier MCP, held by a server that kept running while MCP was loaded again, removes none."

	removed ifNil: [ ^ false ].
	^ (removed includes: aName asString) or: [ removed includes: '*' ]
]

{ #category : 'initialization' }
MCPCatalogChoice >> setRemoved: someNames added: someEntries [

	removed := someNames collect: [ :each | each asString ] as: Set.
	added := someEntries asArray
]
