"
I say that an evaluation reached a name that the code before it was to bring, and did not: no class or other global has it.

	[ (MCPNameToCome named: #ClassNobodyBrought) read ] on: MCPMissingName do: [ :error | error messageText ]
"
Class {
	#name : 'MCPMissingName',
	#superclass : 'Error',
	#instVars : [
		'name'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'accessing' }
MCPMissingName >> messageText [
	"Name the classes closest to it, as they are now, after what the code brought."

	| suggestions |
	suggestions := MCPScopeNameSuggester suggestionsFor: name among: self class environment allClassesAndTraits.
	^ String streamContents: [ :stream |
			  stream << 'Undeclared variable: ' << name << '. The code before it ran, and brought nothing of that name.'.
			  suggestions ifNotEmpty: [ stream << ' Did you mean: ' << (', ' join: suggestions) << '?' ] ]
]

{ #category : 'accessing' }
MCPMissingName >> name [

	^ name
]

{ #category : 'accessing' }
MCPMissingName >> name: aString [

	name := aString
]
