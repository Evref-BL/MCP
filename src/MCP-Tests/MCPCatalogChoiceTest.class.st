"
A user's choice of prompts and resources, given to a registry: the entries it removes from what the registry discovers, the entries it adds, and what the code chose, which wins. MCPToolChoiceTest covers the tools' choice, and MCPUserConfigurationTest reads choices from the user's file.
"
Class {
	#name : 'MCPCatalogChoiceTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Registries',
	#package : 'MCP-Tests',
	#tag : 'Registries'
}

{ #category : 'private' }
MCPCatalogChoiceTest >> metadataUri [
	"The URI of the resource MCP serves, which a registry discovers."

	^ MCPImageMetadataResource resourceUri
]

{ #category : 'private' }
MCPCatalogChoiceTest >> prompt: aName [

	^ (MCPTextPrompt named: aName)
		  messages: { ('user' -> 'Do it.') };
		  yourself
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testAChoiceFromAnEarlierMCPChangesNothing [
	"A server that kept running while MCP was loaded again holds a choice made before choices could remove or add entries."

	self deny: (MCPToolChoice basicNew removes: 'class_get').
	self assertEmpty: MCPCatalogChoice basicNew added
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testACuratedCatalogTakesNothingFromTheChoice [

	| registry |
	registry := MCPPromptRegistry empty.
	registry addPrompt: (self prompt: 'explain').
	registry choice: (MCPCatalogChoice remove: #( '*' ) add: { (self prompt: 'review') }).
	self assert: registry promptNames asArray equals: #( 'explain' )
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testANewChoiceDropsWhatThePreviousOneAdded [

	| registry |
	registry := MCPPromptRegistry default.
	registry choice: (MCPCatalogChoice remove: #(  ) add: {
				 (self prompt: 'review').
				 (self prompt: 'explain') }).
	registry choice: (MCPCatalogChoice remove: #(  ) add: { (self prompt: 'explain') }).
	self deny: (registry promptNames includes: 'review').
	self assert: (registry promptNames includes: 'explain').
	registry choice: MCPCatalogChoice none.
	self deny: (registry promptNames includes: 'explain')
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testARegistryFromAnEarlierMCPTakesAChoice [
	"A server that kept running while MCP was loaded again holds a registry whose newer slots are nil."

	| registry |
	registry := MCPPromptRegistry default.
	#( #choice #keysChosenByHand #keysTheUserAdded ) do: [ :each | registry instVarNamed: each put: nil ].
	self deny: (registry choice removes: 'review').
	registry choice: (MCPCatalogChoice remove: #(  ) add: { (self prompt: 'review') }).
	self assert: (registry promptNames includes: 'review').
	#( #keysChosenByHand #keysTheUserAdded ) do: [ :each | registry instVarNamed: each put: nil ].
	registry addPrompt: (self prompt: 'explain').
	registry removeKey: 'explain'.
	registry choice: MCPCatalogChoice none.
	self assert: (registry promptNames includes: 'review')
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testARemovedResourceIsNotRegistered [

	| registry |
	registry := MCPResourceRegistry default.
	self assert: (registry includesKey: self metadataUri).
	registry choice: (MCPCatalogChoice remove: { self metadataUri } add: #(  )).
	self deny: (registry includesKey: self metadataUri).
	self assert: (registry resourceAt: self metadataUri ifAbsent: [ nil ]) isNil.
	registry choice: MCPCatalogChoice none.
	self assert: (registry includesKey: self metadataUri)
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testAStarRemovesEveryDiscoveredEntry [

	| registry |
	registry := MCPResourceRegistry default.
	registry choice: (MCPCatalogChoice remove: #( '*' ) add: #(  )).
	self assertEmpty: registry entries
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testATemplateIsNamedByItsURITemplate [

	| registry |
	registry := MCPResourceRegistry empty.
	self assert: (registry keyForClass: MCPResourceTemplateTestFixture) equals: 'pharo://greeting/{name}'.
	self assert: (registry keyFor: MCPResourceTemplateTestFixture new) equals: 'pharo://greeting/{name}'
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testAToolRegistryTakesAChoiceForAnyCatalog [
	"Only a choice of tools moves the advertising defaults; any other leaves them."

	| registry |
	registry := MCPToolRegistry default.
	registry choice: (MCPCatalogChoice remove: #( 'evaluate' ) add: #(  )).
	self deny: (registry includesToolNamed: 'evaluate').
	self assert: (registry isToolAdvertisedNamed: 'class_get').
	self deny: (registry isToolAdvertisedNamed: 'repository_search')
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testAnAddedEntryIsServed [

	| mcp |
	mcp := self mcpWithoutObservabilityExport.
	mcp promptRegistry choice: (MCPCatalogChoice remove: #(  ) add: { (self prompt: 'review') }).
	mcp resourceRegistry choice: (MCPCatalogChoice remove: #(  ) add: { (MCPTextResource uri: 'notes://team' text: 'Agreed.') }).
	self assert: ((mcp rpcPromptsList at: #prompts) anySatisfy: [ :each | (each at: #name) = 'review' ]).
	self assert: ((((mcp rpcPromptGet: 'review' arguments: nil) at: #messages) first at: #content) at: #text) equals: 'Do it.'.
	self assert: ((mcp rpcResourcesList at: #resources) anySatisfy: [ :each | (each at: #uri) = 'notes://team' ]).
	self assert: (((mcp rpcResourceRead: 'notes://team') at: #contents) first at: #text) equals: 'Agreed.'.
	self assert: (mcp advertisedCapabilities asJRPCJSON includesKey: #prompts)
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testAnAddedEntryReplacesADiscoveredOne [

	| registry |
	registry := MCPResourceRegistry default.
	registry choice: (MCPCatalogChoice remove: #(  ) add: { (MCPTextResource uri: self metadataUri text: 'Mine.') }).
	self assert: (registry resourceAt: self metadataUri ifAbsent: [ nil ]) readContents first text equals: 'Mine.'.
	registry choice: MCPCatalogChoice none.
	self assert: (registry resourceAt: self metadataUri ifAbsent: [ nil ]) class equals: MCPImageMetadataResource
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testRediscoveringKeepsTheUsersEntries [

	| registry |
	registry := MCPPromptRegistry default.
	registry choice: (MCPCatalogChoice remove: #(  ) add: { (self prompt: 'review') }).
	registry reset.
	self assert: (registry promptNames includes: 'review')
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testRemovingNeverRemovesWhatIsAdded [
	"So a star with an add list leaves exactly the user's entries."

	| registry |
	registry := MCPResourceRegistry default.
	registry choice:
		(MCPCatalogChoice remove: #( '*' 'notes://team' ) add: { (MCPTextResource uri: 'notes://team' text: 'Agreed.') }).
	self assert: registry keys equals: #( 'notes://team' )
]

{ #category : 'tests' }
MCPCatalogChoiceTest >> testWhatTheCodeChoseWins [
	"The choice changes the defaults. An entry the code added stays, whether the code ran before the choice or after it; code that adds an entry under a key the choice added replaces it, and code may remove one."

	| registry mine |
	mine := self prompt: 'review'.
	registry := MCPPromptRegistry default.
	registry addPrompt: mine.
	registry choice: (MCPCatalogChoice remove: #( '*' ) add: { (self prompt: 'review') }).
	self assert: (registry promptNamed: 'review' ifAbsent: [ nil ]) identicalTo: mine.
	registry := MCPPromptRegistry default.
	registry choice: (MCPCatalogChoice remove: #(  ) add: { (self prompt: 'review') }).
	registry addPrompt: mine.
	self assert: (registry promptNamed: 'review' ifAbsent: [ nil ]) identicalTo: mine.
	registry choice: (MCPCatalogChoice remove: #(  ) add: { (self prompt: 'review') }).
	self assert: (registry promptNamed: 'review' ifAbsent: [ nil ]) identicalTo: mine.
	registry := MCPPromptRegistry default.
	registry choice: (MCPCatalogChoice remove: #(  ) add: { (self prompt: 'review') }).
	registry removeKey: 'review'.
	self deny: (registry promptNames includes: 'review').
	registry := MCPResourceRegistry default.
	registry removeKey: self metadataUri.
	registry addResource: MCPImageMetadataResource.
	registry choice: (MCPCatalogChoice remove: #( '*' ) add: #(  )).
	self assert: (registry includesKey: self metadataUri)
]
