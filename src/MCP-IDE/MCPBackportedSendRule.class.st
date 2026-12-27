"
Renraku rule that warns of a message that only PharoBackwardCompatibility implements, in a project that does not load it.

MCP loads that library, so an image with MCP understands messages that a stock image of the same Pharo does not, such as traceNewLine: before the version that added it. Code that sends one passes its tests here and fails in the project's CI.

A project loads the library when one of its baselines names it, or names a project whose own baseline does, as far as the image holds these baselines. The baselines are read, not run: a name that one of their methods holds as a string counts. The baselines of a package are those of its repository, and those that name the package.
"
Class {
	#name : 'MCPBackportedSendRule',
	#superclass : 'ReAbstractRule',
	#traits : 'TMCPAgentRule',
	#classTraits : 'TMCPAgentRule classTrait',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'testing - interest' }
MCPBackportedSendRule class >> checksMethod [

	^ true
]

{ #category : 'accessing' }
MCPBackportedSendRule class >> libraryName [

	^ 'PharoBackwardCompatibility'
]

{ #category : 'accessing' }
MCPBackportedSendRule class >> rationale [

	^ 'MCP loads PharoBackwardCompatibility, which gives this Pharo messages of newer ones. An image without it does not understand them. Send a message this Pharo has, or have the baseline of the project load the library.'
]

{ #category : 'accessing' }
MCPBackportedSendRule class >> ruleName [

	^ 'Only PharoBackwardCompatibility implements it, which MCP loads and the project does not: a stock image does not understand it'
]

{ #category : 'running' }
MCPBackportedSendRule >> agentCheck: aMethod forCritiquesDo: aCriticBlock [

	| backported |
	backported := self backportedSelectorsIn: aMethod.
	(backported isEmpty or: [ self isLibraryLoadedByProjectOf: aMethod package ]) ifTrue: [ ^ self ].
	aMethod sendNodes
		select: [ :each | backported includes: each selector ]
		thenDo: [ :each | aCriticBlock cull: (self createTrivialCritiqueOn: aMethod intervalOf: each hint: each selector) ]
]

{ #category : 'private' }
MCPBackportedSendRule >> backportedSelectorsIn: aMethod [
	"Those the method sends that no method outside the library implements."

	| librarySelectors |
	librarySelectors := self libraryPackages flatCollect: [ :each | each methods collect: [ :method | method selector ] ] as: Set.
	^ (aMethod messages asSet select: [ :each | librarySelectors includes: each ]) select: [ :each |
		  each implementors allSatisfy: [ :implementor | self isLibraryPackage: implementor package ] ]
]

{ #category : 'private' }
MCPBackportedSendRule >> baselinesOf: aPackage [
	"The loaded baselines of the package's project."

	| packageName projectPackageNames |
	packageName := aPackage name asString.
	projectPackageNames := Set new.
	IceRepository repositories do: [ :each |
			| names |
			names := each workingCopy packageNames collect: [ :name | name asString ] as: Set.
			(names includes: packageName) ifTrue: [ projectPackageNames addAll: names ] ].
	^ BaselineOf allSubclasses select: [ :each |
		  (projectPackageNames includes: each package name asString) or: [ (self namesIn: each) includes: packageName ] ]
]

{ #category : 'testing' }
MCPBackportedSendRule >> isLibraryLoadedByProjectOf: aPackage [
	"The library itself needs nobody to load it."

	| found toVisit |
	(self isLibraryPackage: aPackage) ifTrue: [ ^ true ].
	toVisit := (self baselinesOf: aPackage) asOrderedCollection.
	found := toVisit asSet.
	[ toVisit isEmpty ] whileFalse: [
			| names |
			names := self namesIn: toVisit removeFirst.
			(names includes: self class libraryName) ifTrue: [ ^ true ].
			BaselineOf allSubclasses do: [ :each |
					((names includes: (each name asString withoutPrefix: 'BaselineOf')) and: [ (found includes: each) not ]) ifTrue: [
							found add: each.
							toVisit add: each ] ] ].
	^ false
]

{ #category : 'testing' }
MCPBackportedSendRule >> isLibraryPackage: aPackage [

	^ aPackage name asString beginsWith: self class libraryName
]

{ #category : 'private' }
MCPBackportedSendRule >> libraryPackages [

	^ self packageOrganizer packages select: [ :each | self isLibraryPackage: each ]
]

{ #category : 'private' }
MCPBackportedSendRule >> namesIn: aBaseline [
	"The strings its methods hold: the packages, projects and groups it names, among others."

	| names |
	names := Set new.
	aBaseline methods do: [ :method |
			method ast allChildren
				select: [ :node | node isLiteralNode and: [ node value isString ] ]
				thenDo: [ :node | names add: node value asString ] ].
	^ names
]
