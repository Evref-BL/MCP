"
The scope of a critique_run, which can name single methods beside what a method scope takes, each as Class>>selector.

A method named this way adds itself and not its class, so that the rules on classes run only on the classes that the scope names otherwise. The side of the scope is about those classes, and a method's name says its own. A name that finds no method is skipped with a warning, as the other entries are.

	MCPCritiqueScopeQuery new
		methodNames: #( 'MCPTool>>description' );
		methods
"
Class {
	#name : 'MCPCritiqueScopeQuery',
	#superclass : 'MCPCompiledMethodScopeQuery',
	#instVars : [
		'methodNames'
	],
	#category : 'MCP-IDE-Queries',
	#package : 'MCP-IDE',
	#tag : 'Queries'
}

{ #category : 'converting' }
MCPCritiqueScopeQuery >> asDictionary [

	^ super asDictionary
		  at: #methods put: self methodNames;
		  yourself
]

{ #category : 'querying' }
MCPCritiqueScopeQuery >> behaviors [
	"The methods named are looked up here too, since the warnings are those of the last lookup."

	| behaviors |
	behaviors := super behaviors.
	self namedMethods.
	^ behaviors
]

{ #category : 'private - resolution' }
MCPCritiqueScopeQuery >> methodNamed: aName [
	"The method aName names, or nil with a warning."

	| reference |
	reference := (MCPMethodReference fromString: aName) ifNil: [
			             ^ self skipMethodNamed: aName because: ('Could not read {1} as a method. {2}' format: {
						                aName printString.
						                MCPMethodReference helpText }) ].
	(MCPImageLookup classNamed: reference className inScope: 'scope.methods' ifSkipped: [ :warning |
			 self recordMissingName: aName inScope: 'scope.methods'.
			 self recordWarning: warning ]) ifNil: [ ^ nil ].
	^ [ reference compiledMethod ]
		  on: MCPCommandError
		  do: [ :error | error return: (self skipMethodNamed: aName because: error messageText) ]
]

{ #category : 'accessing' }
MCPCritiqueScopeQuery >> methodNames [

	^ methodNames ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPCritiqueScopeQuery >> methodNames: aCollection [

	methodNames := aCollection
]

{ #category : 'querying' }
MCPCritiqueScopeQuery >> methods [
	"A method that the scope names twice, by itself and by its class, is there once."

	| methods |
	methods := super methods.
	self methodNames ifEmpty: [ ^ methods ].
	^ (methods asIdentitySet
		   addAll: self namedMethods;
		   yourself) asArray
]

{ #category : 'private - resolution' }
MCPCritiqueScopeQuery >> namedMethods [

	^ self methodNames collect: [ :each | self methodNamed: each ] thenReject: [ :each | each isNil ]
]

{ #category : 'phrasing' }
MCPCritiqueScopeQuery >> scopePhraseParts [

	^ (self class
		   phraseForNames: (self existingNamesAmong: self methodNames inScope: 'scope.methods')
		   one: ''
		   several: ''
		   many: '{1} methods') ifNil: [ super scopePhraseParts ] ifNotNil: [ :phrase | super scopePhraseParts copyWith: phrase ]
]

{ #category : 'private - resolution' }
MCPCritiqueScopeQuery >> skipMethodNamed: aName because: aReason [

	self recordMissingName: aName inScope: 'scope.methods'.
	^ self recordWarning: aReason , ' scope.methods skipped it.'
]

{ #category : 'testing' }
MCPCritiqueScopeQuery >> usesImplicitImageScope [

	^ super usesImplicitImageScope and: [ self methodNames isEmpty ]
]
