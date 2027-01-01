"
Tests that a tool naming several targets in one call runs every one of them.
"
Class {
	#name : 'MCPToolBatchTest',
	#superclass : 'MCPToolTestCase',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'tests' }
MCPToolBatchTest >> testABatchWhoseTargetsFailForDifferentReasonsHasACodeOfItsOwn [
	"Each target's entry keeps its own reason."

	| result tool |
	tool := MCPToolGetMethod new.
	result := tool batchResultForResults: {
			          (tool errorResultText: 'One failed.' code: 'MethodNotFound' details: Dictionary new).
			          (tool errorResultText: 'Another failed.' code: 'ClassNotFound' details: Dictionary new) }.
	self assert: result isError.
	self assert: ((result structuredContent at: #error) at: #errorCode) equals: 'BatchFailed'.
	self
		assert: (((result structuredContent at: #data) at: #results) collect: [ :each | (each at: #error) at: #errorCode ])
		equals: #( 'MethodNotFound' 'ClassNotFound' )
]

{ #category : 'tests' }
MCPToolBatchTest >> testAnErrorInWhatATargetDeferredAnswersForThatTargetAlone [

	| entries result tool |
	tool := MCPToolGetMethod new.
	result := tool
		          batchResultForTargets: #( 'one' 'two' )
		          request: (MCPToolRequest tool: tool arguments: { (#selector -> #( 'one' 'two' )) } asDictionary)
		          do: [ :request |
				          | target |
				          target := request stringArgumentNamed: 'selector'.
				          target = 'one' ifTrue: [ MCPPostBatchActions defer: [ Error signal: 'What one deferred failed.' ] ].
				          tool successResultText: target data: Dictionary new ].
	entries := (result structuredContent at: #data) at: #results.
	self assert: (result structuredContent at: #summary) equals: 'Got 1 of 2 methods. 1 failed.'.
	self assert: (((entries first at: #error) at: #message) includesSubstring: 'What one deferred failed.').
	self deny: (entries second includesKey: #error)
]

{ #category : 'tests' }
MCPToolBatchTest >> testBatchFailsOnlyWhenEveryTargetFails [
	"Then it says why, as any failed call does: for the reason every target failed for."

	| result |
	result := self callToolWith: {
			          (#class -> 'MCPToolBatchTestTarget').
			          (#selector -> #( 'absentOne' 'absentTwo' )) } asDictionary.
	self assert: (result at: #isError).
	self assert: (self summaryFrom: result) equals: 'Got 0 of 2 methods. 2 failed.'.
	self assert: (((self structuredContentFrom: result) at: #data) at: #results) size equals: 2.
	self assert: ((self errorFrom: result) at: #errorCode) equals: 'MethodNotFound'
]

{ #category : 'tests' }
MCPToolBatchTest >> testBatchKeepsGoingPastAFailingTarget [

	| entries result |
	result := self callToolWith: {
			          (#class -> 'MCPToolBatchTestTarget').
			          (#selector -> #( 'absentSelector' 'readFirst' )) } asDictionary.
	entries := (self dataFrom: result) at: #results.
	self assert: (self summaryFrom: result) equals: 'Got 1 of 2 methods. 1 failed.'.
	self assert: ((entries first at: #error) at: #selector) equals: 'absentSelector'.
	self assert: ((entries second at: #source) includesSubstring: 'readFirst')
]

{ #category : 'tests' }
MCPToolBatchTest >> testBatchReadsAsOneBlockPerTarget [

	| contentText result |
	result := self callToolWith: {
			          (#class -> 'MCPToolBatchTestTarget').
			          (#selector -> #( 'readFirst' 'readSecond' )) } asDictionary.
	contentText := (result at: #content) first at: #text.
	self assert: (contentText beginsWith: 'Got 2 of 2 methods.').
	self assert: (contentText includesSubstring: 'Got method MCPToolBatchTestTarget>>readFirst').
	self assert: (contentText includesSubstring: 'Got method MCPToolBatchTestTarget>>readSecond').
	self assert: (contentText allRangesOfSubstring: 'protocol: reading') size equals: 2
]

{ #category : 'tests' }
MCPToolBatchTest >> testBatchReturnsOneEntryPerTargetInRequestOrder [

	| entries result |
	result := self callToolWith: {
			          (#class -> 'MCPToolBatchTestTarget').
			          (#selector -> #( 'readSecond' 'readFirst' )) } asDictionary.
	entries := (self dataFrom: result) at: #results.
	self assert: (self summaryFrom: result) equals: 'Got 2 of 2 methods.'.
	self assert: entries size equals: 2.
	self assert: ((entries first at: #summary) includesSubstring: 'readSecond').
	self assert: ((entries second at: #summary) includesSubstring: 'readFirst')
]

{ #category : 'tests' }
MCPToolBatchTest >> testClassGetNamesSeveralClasses [

	| entries result |
	result := self
		          callToolNamed: 'class_get'
		          withArguments: { (#name -> #( 'MCPToolBatchTestTarget' 'MCPTool' )) } asDictionary.
	entries := (self dataFrom: result) at: #results.
	self assert: (self summaryFrom: result) equals: 'Got 2 of 2 classes.'.
	self assert: (entries first at: #class) equals: 'MCPToolBatchTestTarget'.
	self assert: (entries second at: #class) equals: 'MCPTool'
]

{ #category : 'tests' }
MCPToolBatchTest >> testMethodsAreReadAcrossClassesAndSides [

	| entries result |
	result := self callToolWith: { (#selector -> #( 'MCPToolBatchTestTarget>>readFirst' 'MCPTool class#toolName' 'MCPTool>>' )) } asDictionary.
	entries := (self dataFrom: result) at: #results.
	self assert: (self summaryFrom: result) equals: 'Got 2 of 3 methods. 1 failed.'.
	self assert: ((entries first at: #summary) includesSubstring: 'MCPToolBatchTestTarget>>readFirst').
	self assert: ((entries second at: #summary) includesSubstring: 'MCPTool class>>toolName').
	self assert: (((entries third at: #error) at: #errorCode)) equals: 'MethodReferenceUnreadable'
]

{ #category : 'tests' }
MCPToolBatchTest >> testOneTargetInAListReadsAsASingleCall [

	| data result |
	result := self callToolWith: {
		          (#class -> 'MCPToolBatchTestTarget').
		          (#selector -> #( 'readFirst' )) } asDictionary.
	data := self dataFrom: result.
	self deny: (data includesKey: #results).
	self assert: (self summaryFrom: result) equals: 'Got method MCPToolBatchTestTarget>>readFirst.'.
	self assert: ((data at: #source) includesSubstring: 'readFirst')
]

{ #category : 'tests' }
MCPToolBatchTest >> testWhatATargetDefersRunsOnceEveryTargetHasRun [
	"So that what it says of the code sees every change the call made."

	| events result tool |
	tool := MCPToolGetMethod new.
	events := OrderedCollection new.
	result := tool
		          batchResultForTargets: #( 'one' 'two' )
		          request: (MCPToolRequest tool: tool arguments: { (#selector -> #( 'one' 'two' )) } asDictionary)
		          do: [ :request |
				          | target |
				          target := request stringArgumentNamed: 'selector'.
				          MCPPostBatchActions defer: [ events add: 'deferred ' , target ].
				          events add: 'ran ' , target.
				          tool successResultText: target data: Dictionary new ].
	self deny: result isError.
	self assert: events asArray equals: #( 'ran one' 'ran two' 'deferred one' 'deferred two' )
]

{ #category : 'private - calling' }
MCPToolBatchTest >> toolName [

	^ 'method_get'
]
