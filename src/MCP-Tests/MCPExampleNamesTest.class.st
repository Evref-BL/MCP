"
Holds that MCP's examples, in its comments and tests, name no fixture of the tasks that measure agents using these tools. Those tasks run in an image MCP is loaded in, where a source search answers with MCP's methods too.
"
Class {
	#name : 'MCPExampleNamesTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Project',
	#package : 'MCP-Tests',
	#tag : 'Project'
}

{ #category : 'tests' }
MCPExampleNamesTest >> testNothingIsNamedLikeATaskFixture [
	"The tasks name their classes with Eval and a capital letter, and their packages with Eval and a dash. An MCP class, comment or method naming one that way is read, in a task's image, as evidence about the task's own classes. Only a text holding Eval can match, so the pattern reads only those."

	| hits matches packageNames pattern |
	pattern := 'Eval-?[A-Z]' asRegex.
	matches := [ :text | (text includesSubstring: 'Eval') and: [ pattern search: text ] ].
	packageNames := self mcpPackageNames.
	self denyEmpty: packageNames.
	hits := OrderedCollection new.
	packageNames do: [ :name |
			| package |
			package := self packageOrganizer packageNamed: name.
			package definedClasses do: [ :class |
				((matches value: class name) or: [ matches value: class comment ]) ifTrue: [ hits add: class name ] ].
			package methods do: [ :method | (matches value: method sourceCode) ifTrue: [ hits add: method printString ] ] ].
	self assert: hits isEmpty description: 'Named like a task fixture: ' , (', ' join: hits)
]
