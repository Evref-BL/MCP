"
Tests for the MCP tool catalog presenter.
"
Class {
	#name : 'MCPToolsCatalogPresenterTest',
	#superclass : 'TestCase',
	#category : 'MCP-UI-Tests-Presenters',
	#package : 'MCP-UI-Tests',
	#tag : 'Presenters'
}

{ #category : 'tests' }
MCPToolsCatalogPresenterTest >> testAnUnfilteredCountNamesTheWholeCatalog [

	| presenter |
	presenter := MCPToolsCatalogPresenter new.

	self assert: (presenter instVarNamed: #countLabel) label equals: presenter allTools size printString , ' tools'
]

{ #category : 'tests' }
MCPToolsCatalogPresenterTest >> testCatalogListsEveryToolTheImageHas [

	self assert: (MCPToolsCatalogPresenter new instVarNamed: #toolsTable) items size equals: MCPToolRegistry default tools size
]

{ #category : 'tests' }
MCPToolsCatalogPresenterTest >> testFilterMatchesDescriptionAndGroupTooNotOnlyTheName [

	| presenter tool |
	presenter := MCPToolsCatalogPresenter new.
	tool := presenter allTools detect: [ :each | each name = 'class_get' ].

	self assert: ((presenter searchTextFor: tool) includesSubstring: 'classes').
	self assert: ((presenter searchTextFor: tool) includesSubstring: 'definition')
]

{ #category : 'tests' }
MCPToolsCatalogPresenterTest >> testFilterNarrowsTheListAndSaysSoInTheCount [

	| presenter table |
	presenter := MCPToolsCatalogPresenter new.
	table := presenter instVarNamed: #toolsTable.

	(presenter instVarNamed: #filterInput) text: 'class'.
	presenter refreshView.

	"The filter reads name, group, title and description, so a tool matches on any of them."
	table items do: [ :each | self assert: ((presenter searchTextFor: each) includesSubstring: 'class') ].
	self assert: (table items anySatisfy: [ :each | each name includesSubstring: 'class' ]).
	self assert: table items size < presenter allTools size.
	self assert: ((presenter instVarNamed: #countLabel) label includesSubstring: ' of ')
]

{ #category : 'tests' }
MCPToolsCatalogPresenterTest >> testRowIconsAreBuiltOncePerToolClass [

	| presenter tool |
	presenter := MCPToolsCatalogPresenter new.
	tool := presenter allTools first.
	self assert: (presenter rowIconFor: tool) identicalTo: (presenter rowIconFor: tool)
]

{ #category : 'tests' }
MCPToolsCatalogPresenterTest >> testRowIconsAreScaledToFitARow [
	"The icon a client is served is 32 square, which a table row clips."

	| presenter tool |
	presenter := MCPToolsCatalogPresenter new.
	tool := presenter allTools first.

	self assert: (tool class toolIconSpec formUsing: MCPStructureIcon) extent equals: 32 @ 32.
	self assert: (presenter rowIconFor: tool) extent equals: presenter rowIconSize @ presenter rowIconSize
]
