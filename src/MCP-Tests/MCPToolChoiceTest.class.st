"
A user's choice of tools, given to a tool registry: the tools it removes from what the registry discovers, those it moves across the advertising defaults, and what a registry configured in code keeps. MCPUserConfigurationTest reads the choice from the user's file.
"
Class {
	#name : 'MCPToolChoiceTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Registries',
	#package : 'MCP-Tests',
	#tag : 'Registries'
}

{ #category : 'tests' }
MCPToolChoiceTest >> testAChoiceMovesToolsAcrossTheDefaults [

	| registry |
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice advertise: #( 'repository_search' ) unadvertise: #( 'tool_search' )).
	self assert: (registry isToolAdvertisedNamed: 'repository_search').
	self deny: (registry isToolAdvertisedNamed: 'tool_search').
	self assert: (registry isToolAdvertisedNamed: 'class_get').
	self deny: (registry isToolAdvertisedNamed: 'method_update')
]

{ #category : 'tests' }
MCPToolChoiceTest >> testAChoiceThatNoLongerRemovesAToolBringsItBack [

	| registry |
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice advertise: #(  ) unadvertise: #(  ) remove: #( 'class_get' )).
	self deny: (registry includesToolNamed: 'class_get').
	registry choice: MCPToolChoice none.
	self assert: (registry includesToolNamed: 'class_get')
]

{ #category : 'tests' }
MCPToolChoiceTest >> testANameInBothListsKeepsItsDefault [

	| choice |
	choice := MCPToolChoice advertise: #( 'tool_search' 'repository_search' ) unadvertise: #( 'tool_search' 'repository_search' ).
	self assert: (choice advertisesToolNamed: 'tool_search' byDefault: true).
	self deny: (choice advertisesToolNamed: 'repository_search' byDefault: false)
]

{ #category : 'tests' }
MCPToolChoiceTest >> testANameNoToolHasIsSkipped [
	"The tool may come from a project this image does not load, or from another release."

	| registry |
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice
			 advertise: #( 'no_such_tool' 'repository_search' )
			 unadvertise: #( 'another_missing_tool' )
			 remove: #( 'a_third_missing_tool' )).
	self assert: (registry isToolAdvertisedNamed: 'repository_search').
	self deny: (registry advertisedToolNames includes: 'no_such_tool').
	self assertCollection: registry toolNames hasSameElements: MCPToolRegistry default toolNames
]

{ #category : 'tests' }
MCPToolChoiceTest >> testANameWrittenOutWinsOverAStar [

	| choice |
	choice := MCPToolChoice advertise: #( '*' 'class_get' ) unadvertise: #( 'tool_search' 'class_get' ).
	self deny: (choice advertisesToolNamed: 'tool_search' byDefault: true).
	self assert: (choice advertisesToolNamed: 'repository_search' byDefault: false).
	self deny: (choice advertisesToolNamed: 'class_get' byDefault: false).
	choice := MCPToolChoice advertise: #( '*' ) unadvertise: #( '*' 'tool_search' ).
	self deny: (choice advertisesToolNamed: 'tool_search' byDefault: true).
	self assert: (choice advertisesToolNamed: 'class_get' byDefault: true).
	self deny: (choice advertisesToolNamed: 'repository_search' byDefault: false)
]

{ #category : 'tests' }
MCPToolChoiceTest >> testARemovedToolIsNotRegistered [
	"It cannot be called or found, and advertising it does not bring it back."

	| registry |
	registry := MCPToolRegistry default.
	registry choice:
		(MCPToolChoice advertise: #( 'repository_search' ) unadvertise: #(  ) remove: #( 'repository_search' 'tool_call' )).
	self deny: (registry includesToolNamed: 'repository_search').
	self deny: (registry includesToolNamed: 'tool_call').
	self deny: (registry isToolAdvertisedNamed: 'repository_search').
	(registry toolsMatchingQuery: 'repository_search') do: [ :each | self deny: each name equals: 'repository_search' ].
	self assert: (registry includesToolNamed: 'class_get')
]

{ #category : 'tests' }
MCPToolChoiceTest >> testAServerConfiguredInCodeKeepsItsTools [
	"The choice changes the defaults, so a server whose code chose its tools keeps them."

	| registry |
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice advertise: #( 'repository_search' ) unadvertise: #( 'class_get' )).
	registry advertiseTools: #( 'class_get' ).
	self assert: registry advertisedToolNames equals: #( 'class_get' ).
	registry advertiseAllTools.
	self assert: (registry isToolAdvertisedNamed: 'class_get')
]

{ #category : 'tests' }
MCPToolChoiceTest >> testAStarNamesEveryTool [
	"A tool added after the choice is named too."

	| registry |
	registry := MCPToolRegistry empty.
	registry choice: (MCPToolChoice advertise: #( '*' ) unadvertise: #(  )).
	registry add: MCPToolSearchTools.
	self assert: (registry isToolAdvertisedNamed: 'tool_search').
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice advertise: #( '*' ) unadvertise: #(  )).
	self assert: (registry isToolAdvertisedNamed: 'repository_search').
	self assert: (registry isToolAdvertisedNamed: 'class_get').
	registry choice: (MCPToolChoice advertise: #(  ) unadvertise: #( '*' )).
	self deny: (registry isToolAdvertisedNamed: 'class_get')
]

{ #category : 'tests' }
MCPToolChoiceTest >> testAStarRemovesEveryTool [

	| registry |
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice advertise: #(  ) unadvertise: #(  ) remove: #( '*' )).
	self assertEmpty: registry tools
]

{ #category : 'tests' }
MCPToolChoiceTest >> testAToolAdvertisedInCodeKeepsTheChoice [
	"advertiseTool: adds one tool to what is advertised, the user's choice included."

	| registry |
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice advertise: #( 'repository_search' ) unadvertise: #( 'tool_search' )).
	registry advertiseTool: 'method_update'.
	self assert: (registry isToolAdvertisedNamed: 'repository_search').
	self deny: (registry isToolAdvertisedNamed: 'tool_search').
	self assert: (registry isToolAdvertisedNamed: 'method_update')
]

{ #category : 'tests' }
MCPToolChoiceTest >> testToolsTheCodeChoseStay [
	"The choice changes what discovery registers. A tool the server's code adds, or names by its class to advertise it, is the code's own choice, whether the code ran before the choice or after it; so is a catalog the code builds."

	| registry removeAll |
	removeAll := MCPToolChoice advertise: #(  ) unadvertise: #(  ) remove: #( '*' ).
	registry := MCPToolRegistry default.
	registry removeTool: 'tool_search'.
	registry addTool: MCPToolSearchTools new.
	registry advertiseTool: MCPToolGetTool.
	registry choice: removeAll.
	self assertCollection: registry toolNames hasSameElements: #( 'tool_search' 'tool_get' ).
	registry := MCPToolRegistry default.
	registry choice: (MCPToolChoice advertise: #(  ) unadvertise: #(  ) remove: #( 'tool_search' )).
	registry addTool: MCPToolSearchTools.
	registry choice: removeAll.
	self assert: registry toolNames asArray equals: #( 'tool_search' ).
	registry := MCPToolRegistry empty.
	registry addTool: MCPToolSearchTools.
	registry choice: removeAll.
	self assert: (registry includesToolNamed: 'tool_search')
]
