"
Tests that a critique run gathers what it goes over once, however many rules it runs.
"
Class {
	#name : 'MCPCritiqueScopeTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests-Critiques',
	#package : 'MCP-Tests',
	#tag : 'Critiques'
}

{ #category : 'tests' }
MCPCritiqueScopeTest >> testGathersTheMethodsOnceForEveryRule [

	| request scopeQuery tool |
	tool := MCPToolRunCritiques new.
	scopeQuery := MCPCountingScopeQuery new
		              classNames: { self class name };
		              yourself.
	request := MCPToolRequest tool: tool arguments: { (#ruleClasses -> {
			            ReAssignmentInBlockRule name.
			            MCPStringConcatenationRule name.
			            ReLongMethodsRule name }) } asDictionary.
	tool queryEntriesForRequest: request scopeQuery: scopeQuery.
	self assert: scopeQuery methodsCount equals: 1
]

{ #category : 'tests' }
MCPCritiqueScopeTest >> testKeepsTheTreesTheCacheWouldForget [
	"Pharo's cache holds a tree weakly, so a tree nothing else holds is parsed again for the next rule."

	| scope tree |
	scope := MCPCritiqueScope on: (MCPCompiledMethodScopeQuery new
			          classNames: { self class name };
			          yourself).
	tree := WeakArray with: (scope treeOf: scope methods first).
	Smalltalk garbageCollect.
	self assert: tree first isNotNil.
	self assert: (scope treeOf: scope methods first) identicalTo: tree first
]
