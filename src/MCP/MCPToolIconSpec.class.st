"
Abstract icon specification used by MCP tools.

Subclasses describe how an icon should be rendered without forcing MCPTool instances to eagerly render PNG data URIs.
"
Class {
	#name : 'MCPToolIconSpec',
	#superclass : 'Object',
	#category : 'MCP-Icons',
	#package : 'MCP',
	#tag : 'Icons'
}

{ #category : 'private - mapping' }
MCPToolIconSpec class >> actionIconForToolNameParts: parts [

	(parts size = 2 and: [ parts first = 'screen' and: [ parts last = 'capture' ] ]) ifTrue: [ ^ #smallScreenshot ].
	^ self iconNameForAction: parts last
]

{ #category : 'private - mapping' }
MCPToolIconSpec class >> actionIconMap [

	^ Dictionary newFrom: {
			  ('compile' -> #editThiner).
			  ('search' -> #search).
			  ('get' -> #inspect).
			  ('read' -> #inspect).
			  ('watch' -> #smallInspectIt).
			  ('call' -> #go).
			  ('verify' -> #accept).
			  ('list' -> #browse).
			  ('discard' -> #trash).
			  ('create' -> #add).
			  ('attach' -> #publish).
			  ('update' -> #edit).
			  ('export' -> #saveToUrl).
			  ('commit' -> #save).
			  ('save' -> #save).
			  ('fetch' -> #smallUpdate).
			  ('reload' -> #autoReload).
			  ('pull' -> #down).
			  ('push' -> #up).
			  ('switch' -> #refreshCircling).
			  ('checkout' -> #openFromUrl).
			  ('adopt' -> #accept).
			  ('load' -> #openFromUrl).
			  ('remove' -> #delete).
			  ('add' -> #add).
			  ('up' -> #up).
			  ('down' -> #down).
			  ('apply' -> #accept).
			  ('revert' -> #undo).
			  ('restore' -> #undo).
			  ('run' -> #play).
			  ('capture' -> #image).
			  ('set' -> #add).
			  ('enable' -> #enable).
			  ('disable' -> #disable).
			  ('clear' -> #clearField).
			  ('evaluate' -> #go).
			  ('into' -> #into).
			  ('over' -> #over).
			  ('through' -> #through).
			  ('restart' -> #restart).
			  ('resume' -> #play).
			  ('terminate' -> #stop).
			  ('repair' -> #repair).
			  ('rewrite' -> #refreshCircling) }
]

{ #category : 'instance creation' }
MCPToolIconSpec class >> baseIconNamed: aBaseIconSymbol badgeIconNamed: aBadgeIconSymbol [

	^ MCPCompositeToolIconSpec baseIconNamed: aBaseIconSymbol badgeIconNamed: aBadgeIconSymbol
]

{ #category : 'instance creation' }
MCPToolIconSpec class >> baseIconNamed: aBaseIconSymbol leftBadgeIconNamed: aLeftBadgeIconSymbol rightBadgeIconNamed: aRightBadgeIconSymbol [

	^ MCPCompositeToolIconSpec
		  baseIconNamed: aBaseIconSymbol
		  leftBadgeIconNamed: aLeftBadgeIconSymbol
		  rightBadgeIconNamed: aRightBadgeIconSymbol
]

{ #category : 'private - mapping' }
MCPToolIconSpec class >> domainIconMap [

	^ Dictionary newFrom: {
			  ('tool' -> #tools).
			  ('repository' -> #git).
			  ('baseline' -> #configuration).
			  ('package' -> #package).
			  ('class' -> #class).
			  ('method' -> #page).
			  ('history' -> #history).
			  ('test' -> #testRunner).
			  ('screen' -> #window).
			  ('debug' -> #bug).
			  ('critique' -> #smallWarning).
			  ('profile' -> #smallProfile).
			  ('image' -> #pharoHalfScale) }
]

{ #category : 'instance creation' }
MCPToolIconSpec class >> forToolName: toolNameString [
	"A name of one word is an action with no domain to draw, so it shows that action's icon alone."

	| actionIcon baseIcon objectIcon parts |
	parts := toolNameString asString substrings: '_'.
	parts ifEmpty: [ ^ self named: #tools ].
	parts size = 1 ifTrue: [ ^ self named: (self iconNameForAction: parts first) ].
	baseIcon := self iconNameForDomain: parts first.
	actionIcon := self actionIconForToolNameParts: parts.
	objectIcon := self objectIconForToolNameParts: parts.
	objectIcon ifNil: [ ^ self baseIconNamed: baseIcon badgeIconNamed: actionIcon ].
	^ self baseIconNamed: baseIcon leftBadgeIconNamed: objectIcon rightBadgeIconNamed: actionIcon
]

{ #category : 'private - mapping' }
MCPToolIconSpec class >> iconNameForAction: actionString [

	^ self actionIconMap at: actionString asString ifAbsent: [ #go ]
]

{ #category : 'private - mapping' }
MCPToolIconSpec class >> iconNameForDomain: domainString [

	^ self domainIconMap at: domainString asString ifAbsent: [ #tools ]
]

{ #category : 'private - mapping' }
MCPToolIconSpec class >> iconNameForObject: objectString [

	^ self objectIconMap at: objectString asString ifAbsent: [ #info ]
]

{ #category : 'testing' }
MCPToolIconSpec class >> isAbstract [

	^ self == MCPToolIconSpec
]

{ #category : 'instance creation' }
MCPToolIconSpec class >> named: anIconSymbol [

	^ MCPNamedToolIconSpec iconNamed: anIconSymbol
]

{ #category : 'private - mapping' }
MCPToolIconSpec class >> objectIconForToolNameParts: parts [

	| objectWord |
	objectWord := self objectWordForToolNameParts: parts.
	objectWord ifNil: [ ^ nil ].
	^ self iconNameForObject: objectWord
]

{ #category : 'private - mapping' }
MCPToolIconSpec class >> objectIconMap [

	^ Dictionary newFrom: {
			  ('identity' -> #info).
			  ('remote' -> #remote).
			  ('change' -> #changeUpdate).
			  ('branch' -> #branch).
			  ('head' -> #up).
			  ('metadata' -> #info).
			  ('source' -> #workspace).
			  ('equivalent' -> #diff).
			  ('implementor' -> #referencesUpsideDown).
			  ('sender' -> #references).
			  ('class' -> #class).
			  ('classSide' -> #rightSide).
			  ('variable' -> #instVarsSelected).
			  ('classVariable' -> #classVarsSelected).
			  ('reference' -> #references).
			  ('selector' -> #keymapBrowser).
			  ('protocol' -> #protocolProtected).
			  ('file' -> #folder).
			  ('entry' -> #changeUpdate).
			  ('version' -> #history).
			  ('coverage' -> #processBrowser).
			  ('name' -> #string).
			  ('superclass' -> #hierarchy).
			  ('package' -> #package).
			  ('comment' -> #comments).
			  ('slot' -> #instVarsSelected).
			  ('slots' -> #collection).
			  ('trait' -> #trait).
			  ('pool' -> #database).
			  ('layout' -> #objects).
			  ('session' -> #announcement).
			  ('candidate' -> #question).
			  ('state' -> #info).
			  ('expression' -> #workspace).
			  ('breakpoint' -> #breakpoint).
			  ('method' -> #page).
			  ('test' -> #testRunner) }
]

{ #category : 'private - mapping' }
MCPToolIconSpec class >> objectWordForToolNameParts: parts [

	| domain middle |
	parts size < 3 ifTrue: [ ^ nil ].
	domain := parts first.
	middle := parts copyFrom: 2 to: parts size - 1.
	domain = 'class' ifTrue: [
			(middle includes: 'side') ifTrue: [ ^ 'classSide' ].
			(middle includes: 'slots') ifTrue: [ ^ 'slots' ].
			(middle includes: 'slot') ifTrue: [ ^ 'slot' ].
			(middle includes: 'traits') ifTrue: [ ^ 'trait' ].
			(middle includes: 'variables') ifTrue: [ ^ 'classVariable' ].
			(middle includes: 'pools') ifTrue: [ ^ 'pool' ].
			^ middle last ].
	domain = 'method' ifTrue: [
			(middle includes: 'class') ifTrue: [ ^ 'class' ].
			(middle includes: 'variable') ifTrue: [ ^ 'variable' ].
			(middle includes: 'reference') ifTrue: [ ^ 'reference' ].
			^ middle first ].
	^ middle first
]

{ #category : 'comparing' }
MCPToolIconSpec >> cacheKey [

	self subclassResponsibility
]

{ #category : 'rendering' }
MCPToolIconSpec >> formUsing: anIconFactory [

	self subclassResponsibility
]

{ #category : 'rendering' }
MCPToolIconSpec >> renderUsing: anIconFactory [

	^ anIconFactory iconForForm: (self formUsing: anIconFactory)
]
