"
Instance-scoped catalog of MCP tools.

Two words, consistently. A *registered* tool is in the catalog and reachable through tool_search, tool_get and tool_call. An *advertised* tool is also in tools/list. advertisedToolNames carries that choice in three states: nil leaves it to the defaults, #all advertises everything, and a set of names advertises exactly those. The defaults are each tool's own default exposure, as the user's toolChoice moves them, except for a client that searches its tools itself, which is shown every tool but the catalog's own (searchesToolsItself:).

The defaults therefore depend on who asks. MCP keeps no session, so the client is the one a modern request's _meta names, else the last to initialize, which the server notes here as initializedClient.

Holding, discovery and rediscovery come from MCPRegistry. What lives here is the advertising split, which the other registries have no equivalent of, the tools the user's toolChoice removes from discovery (classesToRegister), and the ranking tool_search uses.
"
Class {
	#name : 'MCPToolRegistry',
	#superclass : 'MCPRegistry',
	#instVars : [
		'advertisedToolNames',
		'toolChoice',
		'initializedClient'
	],
	#category : 'MCP-Registries',
	#package : 'MCP',
	#tag : 'Registries'
}

{ #category : 'advertising' }
MCPToolRegistry class >> searchesToolsItself: aClientInfo [
	"Whether this client searches its tools itself: it shows its model their names and loads a tool's schema when the model looks for it. Listing every tool then costs it little, and tool_search would only be a second search behind its own. Known by the name its clientInfo gives, since the protocol version cannot tell: Claude Code, Antigravity, and Codex from 0.142.2, which put MCP tools behind its tool search."

	| clientName |
	aClientInfo isDictionary ifFalse: [ ^ false ].
	clientName := aClientInfo mcpAt: #name ifAbsent: [ nil ].
	(#( 'claude-code' 'antigravity-client' ) includes: clientName) ifTrue: [ ^ true ].
	^ clientName = 'codex-mcp-client' and: [ self version: (aClientInfo mcpAt: #version ifAbsent: [ nil ]) isAtLeast: #( 0 142 2 ) ]
]

{ #category : 'advertising' }
MCPToolRegistry class >> version: aString isAtLeast: someNumbers [
	"Whether a dotted version such as 0.155.0 is someNumbers or later. A pre-release suffix is ignored, and a version that is not a string is not later than anything."

	| numbers |
	aString isString ifFalse: [ ^ false ].
	numbers := ((aString copyUpTo: $-) substrings: '.') collect: [ :each | each asInteger ifNil: [ 0 ] ].
	someNumbers withIndexDo: [ :minimum :index |
			| number |
			number := numbers at: index ifAbsent: [ 0 ].
			number = minimum ifFalse: [ ^ number > minimum ] ].
	^ true
]

{ #category : 'tools' }
MCPToolRegistry >> addTool: aToolOrToolClass [
	"Add a tool to the catalog, as a class or as a ready instance, and answer it."

	^ self add: aToolOrToolClass
]

{ #category : 'tools' }
MCPToolRegistry >> addTools: toolsOrToolClasses [

	^ self addAll: toolsOrToolClasses
]

{ #category : 'advertising' }
MCPToolRegistry >> advertiseAllTools [

	advertisedToolNames := #all
]

{ #category : 'advertising' }
MCPToolRegistry >> advertiseTool: aToolOrToolClassOrName [
	"Show one more tool in tools/list. The advertised set can be implicit, meaning each tool's own default or all of them, so it is materialized before one name is added to it."

	self advertiseTools: (self advertisedToolNames copyWith: (self advertisedNameFor: aToolOrToolClassOrName))
]

{ #category : 'advertising' }
MCPToolRegistry >> advertiseToolDefaults [

	advertisedToolNames := nil
]

{ #category : 'advertising' }
MCPToolRegistry >> advertiseTools: toolsOrToolClassesOrNames [
	"Say which tools tools/list should show, as classes, tool instances or names. Anything not in the catalog yet is added, so the order of configuration does not matter for a class. A bare name matching nothing is a typo, and the error says what it may have meant."

	| names |
	names := toolsOrToolClassesOrNames collect: [ :each | self advertisedNameFor: each ].
	names do: [ :each | self heldToolNameFor: each ].
	advertisedToolNames := names asSet
]

{ #category : 'private - advertising' }
MCPToolRegistry >> advertisedNameFor: aToolOrToolClassOrName [
	"Answer the tool name this stands for. A tool given as a class or an instance is the code's own choice: it is added to the catalog when it is not there yet, and stays there whatever discovery later leaves out. A name stands for whatever tool the catalog holds."

	| toolName |
	toolName := self toolNameFor: aToolOrToolClassOrName.
	aToolOrToolClassOrName isString ifTrue: [ ^ toolName ].
	(self includesToolNamed: toolName)
		ifTrue: [ self keysChosenByHand add: toolName ]
		ifFalse: [ self addTool: aToolOrToolClassOrName ].
	^ toolName
]

{ #category : 'advertising' }
MCPToolRegistry >> advertisedToolNames [

	^ self advertisedTools collect: [ :each | each name ] as: Array
]

{ #category : 'advertising' }
MCPToolRegistry >> advertisedTools [

	^ (self tools select: [ :each | self isToolAdvertised: each ]) asArray
]

{ #category : 'advertising' }
MCPToolRegistry >> advertisedToolsDictionary [
	"Keyed by tool name for lookup, ordered so tools/list keeps the order the catalog ranked them in. Clients cache that list and feed it to a model, so a surface that reshuffles between calls costs cache hits for no reason."

	| dictionary |
	dictionary := OrderedDictionary new.
	self advertisedTools do: [ :tool | dictionary at: tool name put: tool ].
	^ dictionary
]

{ #category : 'discovery' }
MCPToolRegistry >> classesToRegister [
	"Every tool that registers itself, but those the user's choice removes and the code did not choose. A tool the code chose stays discovered, so that it goes when its class does."

	| choice chosen |
	choice := self toolChoice.
	chosen := self keysChosenByHand.
	^ super classesToRegister reject: [ :each |
		  (choice removesToolNamed: each toolName) and: [ (chosen includes: each toolName) not ] ]
]

{ #category : 'tools' }
MCPToolRegistry >> contractForTool: aTool [

	| contract |
	contract := aTool contract.
	contract at: #exposure put: (self exposureForTool: aTool).
	^ contract
]

{ #category : 'tools' }
MCPToolRegistry >> contractForToolNamed: aToolName [

	^ self contractForTool: (self toolNamed: aToolName ifAbsent: [ self signalMissingToolNamed: aToolName ])
]

{ #category : 'tools' }
MCPToolRegistry >> descriptionWeightForTool: aTool queryTerm: aTerm [
	"Descriptions are prose, so common words like 'the' appear in most of them. A term found only here refines the ranking of a tool that already matches; it never makes one a match."

	| description |
	description := self read: [ :tool | tool description asLowercase ] of: aTool ifUnreadable: [ '' ].
	^ ((self queryTermAlternativesFor: aTerm) anySatisfy: [ :each | each size >= 3 and: [ description includesSubstring: each ] ])
		  ifTrue: [ 2 ]
		  ifFalse: [ 0 ]
]

{ #category : 'advertising' }
MCPToolRegistry >> exposureForTool: aTool [

	^ (self isToolAdvertised: aTool)
		  ifTrue: [ 'static' ]
		  ifFalse: [ 'discoverable' ]
]

{ #category : 'private - tools' }
MCPToolRegistry >> groupNameOf: aTool [

	^ self read: [ :tool | tool groupName ] of: aTool ifUnreadable: [ MCPTool otherGroupName ]
]

{ #category : 'private - tools' }
MCPToolRegistry >> heldToolNameFor: aToolOrToolClassOrName [
	"Answer the name of the tool this stands for, refusing one the catalog does not hold, so that a typo or a tool since renamed is reported rather than configuring nothing."

	| toolName |
	toolName := self toolNameFor: aToolOrToolClassOrName.
	(self includesToolNamed: toolName) ifFalse: [ self signalMissingToolNamed: toolName ].
	^ toolName
]

{ #category : 'tools' }
MCPToolRegistry >> identityWeightForTool: aTool queryTerm: aTerm [
	"Answer how strongly aTerm identifies aTool through its name, keywords, or title. Terms shorter than three characters only count as an exact name segment or keyword: matching them as substrings would make every tool a match."

	| alternatives keywords substringTerms title toolName |
	alternatives := self queryTermAlternativesFor: aTerm.
	toolName := aTool name asLowercase.
	(alternatives anySatisfy: [ :each | (toolName findTokens: '-_') includes: each ]) ifTrue: [ ^ 10 ].
	keywords := self read: [ :tool | tool keywords ] of: aTool ifUnreadable: [ #(  ) ].
	(alternatives anySatisfy: [ :each | keywords includes: each ]) ifTrue: [ ^ 6 ].
	substringTerms := alternatives select: [ :each | each size >= 3 ].
	(substringTerms anySatisfy: [ :each | toolName includesSubstring: each ]) ifTrue: [ ^ 5 ].
	title := self read: [ :tool | tool title asLowercase ] of: aTool ifUnreadable: [ '' ].
	(substringTerms anySatisfy: [ :each | title includesSubstring: each ]) ifTrue: [ ^ 3 ].
	^ 0
]

{ #category : 'testing' }
MCPToolRegistry >> includesToolNamed: aToolName [

	^ self includesKey: aToolName
]

{ #category : 'advertising' }
MCPToolRegistry >> initializedClient: aClientInfo [
	"Note the client that last initialized, whose requests do not say who it is."

	initializedClient := aClientInfo
]

{ #category : 'discovery' }
MCPToolRegistry >> isEntry: aTool before: anotherTool [
	"Grouped, then alphabetical within a group, which is how the catalog reads to someone scanning it."

	| group otherGroup |
	group := self groupNameOf: aTool.
	otherGroup := self groupNameOf: anotherTool.
	^ group = otherGroup
		  ifTrue: [ aTool name <= anotherTool name ]
		  ifFalse: [ group <= otherGroup ]
]

{ #category : 'tools' }
MCPToolRegistry >> isTool: aTool rankedBefore: anotherTool [
	"Break a score tie in favor of the more general tool: fewer name segments first, then alphabetically."

	| segments otherSegments |
	segments := (aTool name findTokens: '-_') size.
	otherSegments := (anotherTool name findTokens: '-_') size.
	segments = otherSegments ifTrue: [ ^ aTool name <= anotherTool name ].
	^ segments < otherSegments
]

{ #category : 'advertising' }
MCPToolRegistry >> isToolAdvertised: aTool [

	advertisedToolNames ifNil: [
		^ self toolChoice advertisesToolNamed: aTool name byDefault: (self isToolAdvertisedByDefault: aTool) ].
	advertisedToolNames = #all ifTrue: [ ^ true ].
	^ advertisedToolNames includes: aTool name
]

{ #category : 'advertising' }
MCPToolRegistry >> isToolAdvertisedByDefault: aTool [
	"A client that searches its tools itself is shown every tool but the catalog's own, which would only put a second search behind its own; any other client, the tools whose own default is to be listed."

	^ (self class searchesToolsItself: self requestClient)
		  ifTrue: [ (self groupNameOf: aTool) ~= MCPTool toolCatalogGroupName ]
		  ifFalse: [ aTool defaultExposure = 'static' ]
]

{ #category : 'testing' }
MCPToolRegistry >> isToolAdvertisedNamed: aToolName [

	^ self isToolAdvertised: (self toolNamed: aToolName ifAbsent: [ ^ false ])
]

{ #category : 'entries' }
MCPToolRegistry >> keyFor: aTool [

	^ aTool name
]

{ #category : 'tools' }
MCPToolRegistry >> listingsOf: someTools [
	"What tools/list says of each of someTools. A tool that cannot say what it takes is left out, so that the list still names every other tool."

	^ someTools
		  collect: [ :each | self read: [ :tool | tool asJRPCJSON ] of: each ifUnreadable: [ nil ] ]
		  thenReject: [ :each | each isNil ]
]

{ #category : 'tools' }
MCPToolRegistry >> queryTermAlternativesFor: aTerm [

	| alternatives singular term |
	term := aTerm asString asLowercase.
	alternatives := OrderedCollection with: term.
	singular := self singularSearchTermFor: term.
	singular = term ifFalse: [ alternatives add: singular ].
	^ alternatives asSet asArray
]

{ #category : 'tools' }
MCPToolRegistry >> queryTermsFrom: queryString [

	| normalized |
	normalized := queryString ifNil: [ ^ #(  ) ] ifNotNil: [ :value | value asString trimBoth asLowercase ].
	normalized isEmpty ifTrue: [ ^ #(  ) ].
	^ normalized findTokens: ' -_'
]

{ #category : 'private - tools' }
MCPToolRegistry >> read: aBlock of: aTool ifUnreadable: defaultBlock [
	"What aBlock reads of aTool's metadata, or what defaultBlock answers when the tool cannot say. A tool loaded from another project may leave its title, description or schema unimplemented, or fail computing one, and the catalog still answers for every other tool, and for that one by what else it says."

	^ [ aBlock value: aTool ]
		  on: Error
		  do: [ :error | error return: defaultBlock value ]
]

{ #category : 'entries' }
MCPToolRegistry >> registeredClass [

	^ MCPTool
]

{ #category : 'tools' }
MCPToolRegistry >> removeTool: aToolOrToolClassOrName [

	self removeKey: (self heldToolNameFor: aToolOrToolClassOrName)
]

{ #category : 'advertising' }
MCPToolRegistry >> requestClient [
	"The client asking: the one a modern request's _meta names, else the last to initialize, since MCP keeps no session."

	| info |
	info := MCPRequestMeta value ifNotNil: [ :meta | meta mcpAt: MCP modernClientInfoKey ifAbsent: [ nil ] ].
	^ info isDictionary
		  ifTrue: [ info ]
		  ifFalse: [ initializedClient ]
]

{ #category : 'tools' }
MCPToolRegistry >> scoreForTool: aTool queryTerms: queryTerms [
	"Term coverage dominates the score and the matched field breaks ties. Only a term identifying the tool counts as coverage, so a tool reached through its description alone scores zero and is not a match."

	| matchedTerms fieldWeight |
	matchedTerms := 0.
	fieldWeight := 0.
	queryTerms do: [ :term |
			| weight |
			weight := self identityWeightForTool: aTool queryTerm: term.
			weight > 0
				ifTrue: [
						matchedTerms := matchedTerms + 1.
						fieldWeight := fieldWeight + weight ]
				ifFalse: [ fieldWeight := fieldWeight + (self descriptionWeightForTool: aTool queryTerm: term) ] ].
	matchedTerms = 0 ifTrue: [ ^ 0 ].
	^ matchedTerms * 100 + fieldWeight
]

{ #category : 'tools' }
MCPToolRegistry >> searchMetadataForTool: aTool [
	"A search entry says whether the tool is advertised, as its contract does: a client that calls only the tools it lists has to reach the others another way. It has no schema for them either, so their entries also name their arguments, in the order the schema declares them, and the ones it requires. A tool that cannot give its description or schema is still entered, by its name."

	| metadata schema |
	metadata := self read: [ :tool | tool searchMetadata ] of: aTool ifUnreadable: [
			            Dictionary new
				            at: #name put: aTool name;
				            at: #description put: '';
				            yourself ].
	metadata at: #exposure put: (self exposureForTool: aTool).
	(self isToolAdvertised: aTool) ifTrue: [ ^ metadata ].
	schema := self read: [ :tool | tool inputSchema ] of: aTool ifUnreadable: [ ^ metadata ].
	metadata
		at: #arguments put: ((schema properties ifNil: [ #(  ) ]) collect: [ :each | each name ] as: Array);
		at: #requiredArguments put: (schema required ifNil: [ #(  ) ]) asArray.
	^ metadata
]

{ #category : 'tools' }
MCPToolRegistry >> signalMissingToolNamed: aToolName [
	"A name that does not resolve is the caller's mistake, not the server's, so it reads as one. It points to tool_search only for a client that lists it: another one searches with its own."

	| suggestions details |
	suggestions := MCPSelectorSuggestion namesLike: aToolName among: self toolNames.
	details := Dictionary new
		           at: #tool put: aToolName;
		           yourself.
	suggestions ifNotEmpty: [ details at: #suggestedTools put: suggestions ].
	MCPCommandError
		signalErrorCode: #ToolNotFound
		message: (String streamContents: [ :stream |
					 stream << 'No MCP tool named ' << aToolName << '.'.
					 suggestions
						 ifEmpty: [ (self isToolAdvertisedNamed: MCPToolSearchTools toolName) ifTrue: [ stream << ' Use tool_search to find one.' ] ]
						 ifNotEmpty: [ stream << ' Did you mean: ' << (', ' join: suggestions) << '?' ] ])
		details: details
]

{ #category : 'tools' }
MCPToolRegistry >> singularSearchTermFor: aTerm [

	| term |
	term := aTerm asString asLowercase.
	(term endsWith: 'ies') ifTrue: [ ^ (term allButLast: 3) , 'y' ].
	(term endsWith: 'ses') ifTrue: [ ^ term allButLast: 2 ].
	((term endsWith: 's') and: [ (term endsWith: 'ss') not ]) ifTrue: [ ^ term allButLast ].
	^ term
]

{ #category : 'advertising' }
MCPToolRegistry >> toolChoice [
	"The user's choice of tools: those discovery leaves out of the catalog, and those it moves across their default exposure while advertising is left to the defaults."

	^ toolChoice ifNil: [ MCPToolChoice none ]
]

{ #category : 'advertising' }
MCPToolRegistry >> toolChoice: aToolChoice [

	toolChoice := aToolChoice.
	self noteChanged
]

{ #category : 'tools' }
MCPToolRegistry >> toolGroups [

	| groups |
	groups := OrderedCollection new.
	self tools do: [ :tool |
			| group groupName |
			groupName := self groupNameOf: tool.
			group := groups detect: [ :each | each key = groupName ] ifNone: [
					         groups add: groupName -> OrderedCollection new.
					         groups last ].
			group value add: tool class ].
	^ groups collect: [ :each | each key -> each value asArray ] as: Array
]

{ #category : 'private - tools' }
MCPToolRegistry >> toolNameFor: aToolOrToolClassOrName [
	"Symbols answer a String, because a Symbol never equals the String a tool answers for its name."

	aToolOrToolClassOrName isString ifTrue: [ ^ aToolOrToolClassOrName asString ].
	^ aToolOrToolClassOrName isBehavior
		  ifTrue: [ aToolOrToolClassOrName toolName ]
		  ifFalse: [ aToolOrToolClassOrName name ]
]

{ #category : 'tools' }
MCPToolRegistry >> toolNamed: aToolName ifAbsent: absentBlock [

	^ self at: aToolName ifAbsent: absentBlock
]

{ #category : 'tools' }
MCPToolRegistry >> toolNames [

	^ self keys
]

{ #category : 'tools' }
MCPToolRegistry >> tools [

	^ self entries
]

{ #category : 'tools' }
MCPToolRegistry >> toolsMatchingQuery: queryString [
	"Answer the tools matching queryString, best match first. Query words rank tools instead of gating them, so a tool matching only some of the words is still answered. An empty query matches nothing."

	| queryTerms scoredTools |
	queryTerms := self queryTermsFrom: queryString.
	queryTerms ifEmpty: [ ^ #(  ) ].
	scoredTools := OrderedCollection new.
	self tools do: [ :tool |
			| score |
			score := self scoreForTool: tool queryTerms: queryTerms.
			score > 0 ifTrue: [ scoredTools add: score -> tool ] ].
	scoredTools sort: [ :left :right |
			left key = right key
				ifTrue: [ self isTool: left value rankedBefore: right value ]
				ifFalse: [ left key > right key ] ].
	^ scoredTools collect: [ :each | each value ] as: Array
]

{ #category : 'advertising' }
MCPToolRegistry >> unadvertiseTool: aToolOrToolClassOrName [
	"Stop showing one tool in tools/list. It stays in the catalog, so tool_search still finds it and tool_call still runs it."

	self advertiseTools: (self advertisedToolNames copyWithout: (self heldToolNameFor: aToolOrToolClassOrName))
]
