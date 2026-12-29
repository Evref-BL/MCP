"
What one critique_run goes over: the methods, the behaviors and the packages of its scope, each kind in the order its hits are listed, and the syntax trees of the methods.

Every rule goes over the same ones, and there are many rules. So each kind is gathered and sorted once, when the first rule that checks it asks. A tree is kept too, because Pharo's cache holds it weakly: without this each rule would parse every method again.
"
Class {
	#name : 'MCPCritiqueScope',
	#superclass : 'Object',
	#instVars : [
		'scopeQuery',
		'methods',
		'behaviors',
		'packages',
		'trees'
	],
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'instance creation' }
MCPCritiqueScope class >> on: aScopeQuery [

	^ self new setScopeQuery: aScopeQuery
]

{ #category : 'accessing' }
MCPCritiqueScope >> behaviors [

	^ behaviors ifNil: [ behaviors := self sort: scopeQuery behaviors by: [ :each | each name ] ]
]

{ #category : 'releasing' }
MCPCritiqueScope >> forgetTrees [
	"The next rule parses the methods again."

	trees := IdentityDictionary new
]

{ #category : 'accessing' }
MCPCritiqueScope >> giveBackNodesOf: aTree [
	"Pharo builds the node a rewrite rule proposes from nodes of the method: what a list pattern such as `@arguments matched is not copied. Each then has the new node for parent, and a later rule that asks it for its method gets nil. Renraku gives each such rule a copy of the tree; here every node takes back the parent it had, which costs nothing where a rule proposes nothing."

	aTree nodesDo: [ :node | node children do: [ :child | child parent: node ] ]
]

{ #category : 'initialization' }
MCPCritiqueScope >> initialize [

	super initialize.
	trees := IdentityDictionary new
]

{ #category : 'testing' }
MCPCritiqueScope >> isCountable [
	"Whether every rule can run to its end while a caller waits: the scope names where to look, and holds no more methods than this keeps the trees of."

	^ scopeQuery usesImplicitImageScope not and: [ self methods size <= self maximumTrees ]
]

{ #category : 'private' }
MCPCritiqueScope >> maximumTrees [
	"A scope can be the whole image, whose trees would fill the memory. The methods past this many are parsed again for each rule."

	^ 5000
]

{ #category : 'accessing' }
MCPCritiqueScope >> methods [

	^ methods ifNil: [
			  methods := self
				             sort: scopeQuery methods
				             by: [ :each | String streamContents: [ :stream | stream << each methodClass name << '>>' << each selector ] ] ]
]

{ #category : 'accessing' }
MCPCritiqueScope >> packages [

	^ packages ifNil: [ packages := self sort: self packagesInScope by: [ :each | each name ] ]
]

{ #category : 'private' }
MCPCritiqueScope >> packagesInScope [

	scopeQuery usesImplicitImageScope ifTrue: [ ^ self packageOrganizer packages ].
	^ scopeQuery packageNames
		  collect: [ :each | scopeQuery packageNamed: each inScope: 'scope.packages' ]
		  thenSelect: [ :each | each isNotNil ]
]

{ #category : 'initialization' }
MCPCritiqueScope >> setScopeQuery: aScopeQuery [

	scopeQuery := aScopeQuery
]

{ #category : 'private' }
MCPCritiqueScope >> sort: aCollection by: aBlock [
	"The elements by the name aBlock gives each, which is asked once of each."

	| named |
	named := aCollection collect: [ :each | (aBlock value: each) -> each ] as: Array.
	named sort: [ :left :right | left key <= right key ].
	^ named collect: [ :each | each value ]
]

{ #category : 'accessing' }
MCPCritiqueScope >> treeOf: aMethod [

	^ trees at: aMethod ifAbsent: [
			  | tree |
			  tree := aMethod ast.
			  trees size < self maximumTrees ifTrue: [ trees at: aMethod put: tree ].
			  tree ]
]
