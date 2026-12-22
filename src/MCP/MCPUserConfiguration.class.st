"
A user's configuration of every MCP server they run, read from config.json in MCP's folder of their configuration (MCPUserSettings) when a server starts, and again when an image that holds a server starts again. It gives one choice per catalog: MCPToolChoice for tools, MCPCatalogChoice for prompts and resources.

	{
		""tools"": { ""remove"": [ ""evaluate"" ], ""advertise"": [ ""test_coverage_run"" ], ""unadvertise"": [ ""critique_run"" ] },
		""prompts"": { ""add"": [ { ""name"": ""review"", ""arguments"": [ { ""name"": ""class"", ""required"": true } ], ""messages"": [ { ""role"": ""user"", ""text"": ""Review {{class}}."" } ] } ] },
		""resources"": { ""remove"": [ ""pharo://image/metadata"" ], ""add"": [ { ""uri"": ""file:///Users/me/conventions.md"", ""mimeType"": ""text/markdown"" }, { ""uri"": ""notes://team"", ""text"": ""..."" } ] }
	}

remove names entries by name, or resources by URI or URI template, and * names every one. add defines prompts (MCPTextPrompt) and resources (MCPTextResource, MCPFileResource); tools take no add, since loading a package is what adds a tool. advertise and unadvertise move tools across the advertising defaults.

It is read leniently, since nothing a user writes stops a server: a single value stands for a list of one, a message may be a plain text, which is a user's, and an entry that makes no sense is left out. tools.json, which earlier releases read, gives the tools section when config.json has none.
"
Class {
	#name : 'MCPUserConfiguration',
	#superclass : 'Object',
	#instVars : [
		'tools',
		'prompts',
		'resources'
	],
	#category : 'MCP-Server',
	#package : 'MCP',
	#tag : 'Server'
}

{ #category : 'private - reading' }
MCPUserConfiguration class >> argumentIn: aValue [
	"The argument an entry of a prompt's arguments declares: an object with a name, or a lone name. Only true makes it required, not a string that says yes."

	| argumentName |
	aValue isDictionary ifFalse: [
		^ (self nameIn: aValue) ifNotNil: [ :given | MCPStructurePromptArgument name: given description: nil required: false ] ].
	argumentName := (self nameAt: 'name' in: aValue) ifNil: [ ^ nil ].
	^ MCPStructurePromptArgument
		  name: argumentName
		  description: (self textAt: 'description' in: aValue)
		  required: (aValue at: 'required' ifAbsent: [ nil ]) == true
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> choiceIn: aSection adding: aBlock [
	"The choice a section of prompts or resources gives: the names it removes, and the entries aBlock makes from its add list, but those it answers nil for or cannot make."

	aSection isDictionary ifFalse: [ ^ MCPCatalogChoice none ].
	^ MCPCatalogChoice remove: (self namesAt: 'remove' in: aSection) add: ((self listAt: 'add' in: aSection)
			   collect: [ :each |
					   [ aBlock value: each ]
						   on: Error
						   do: [ :error | error return: nil ] ]
			   thenReject: [ :each | each isNil ])
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> fileUriFor: aString [
	"The file: URI aString is, or that of the file it names by an absolute path; nil for anything else."

	| file |
	(aString asLowercase beginsWith: 'file:') ifTrue: [ ^ aString ].
	file := aString asFileReference.
	file isAbsolute ifFalse: [ ^ nil ].
	^ file asZnUrl printString
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> listAt: aKey in: aDictionary [
	"The values aDictionary holds under aKey, as listIn: reads them."

	^ self listIn: (aDictionary at: aKey ifAbsent: [ nil ])
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> listIn: aValue [
	"The values a list gives, or the one a lone value is; null gives none."

	aValue ifNil: [ ^ #(  ) ].
	^ aValue isArray
		  ifTrue: [ aValue ]
		  ifFalse: [ { aValue } ]
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> messageIn: aValue [
	"A message of a prompt, as its role associated with its text: an object with a role, user or assistant, and a text, or a plain text, which is a user's. Nil for anything else."

	| role |
	aValue isString ifTrue: [ ^ 'user' -> aValue ].
	aValue isDictionary ifFalse: [ ^ nil ].
	role := ((self nameAt: 'role' in: aValue) ifNil: [ 'user' ]) asLowercase.
	(#( 'user' 'assistant' ) includes: role) ifFalse: [ ^ nil ].
	^ (self textAt: 'text' in: aValue) ifNotNil: [ :text | role -> text ]
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> nameAt: aKey in: aDictionary [
	"The name aDictionary holds under aKey, as nameIn: reads it."

	^ self nameIn: (aDictionary at: aKey ifAbsent: [ nil ])
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> nameIn: aValue [
	"aValue as a name, trimmed, or nil when it is no string or a blank one."

	aValue isString ifFalse: [ ^ nil ].
	^ aValue trimBoth ifEmpty: [ nil ]
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> namesAt: aKey in: aDictionary [
	"The names aDictionary holds under aKey, as namesIn: reads them."

	^ self namesIn: (aDictionary at: aKey ifAbsent: [ nil ])
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> namesIn: aValue [
	"The names a list gives, or the one a lone name is, each trimmed; what is no name is left out."

	^ (self listIn: aValue) collect: [ :each | self nameIn: each ] thenReject: [ :each | each isNil ]
]

{ #category : 'instance creation' }
MCPUserConfiguration class >> none [
	"The configuration of a user who wrote none: every catalog keeps its defaults."

	^ self new setTools: MCPToolChoice none prompts: MCPCatalogChoice none resources: MCPCatalogChoice none
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> objectInFileNamed: aString of: someUserSettings [
	"The JSON object the file holds, or an empty one when there is no such file or it holds anything else."

	| json |
	json := [ STONJSON fromString: ((someUserSettings textOfFileNamed: aString) ifNil: [ ^ Dictionary new ]) ]
		        on: Error
		        do: [ :error | ^ Dictionary new ].
	^ json isDictionary
		  ifTrue: [ json ]
		  ifFalse: [ Dictionary new ]
]

{ #category : 'instance creation' }
MCPUserConfiguration class >> of: someUserSettings [
	"The configuration the user's config.json gives, its tools section from tools.json when it has none."

	| json |
	json := self objectInFileNamed: 'config.json' of: someUserSettings.
	^ self new
		  setTools: (self toolChoiceIn: (json at: 'tools' ifAbsent: [ self objectInFileNamed: 'tools.json' of: someUserSettings ]))
		  prompts: (self choiceIn: (json at: 'prompts' ifAbsent: [ nil ]) adding: [ :each | self promptIn: each ])
		  resources: (self choiceIn: (json at: 'resources' ifAbsent: [ nil ]) adding: [ :each | self resourceIn: each ])
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> promptIn: aValue [
	"The prompt an entry of the prompts' add list defines, or nil when it has no name or one of its messages makes no sense."

	| promptName messages |
	aValue isDictionary ifFalse: [ ^ nil ].
	promptName := (self nameAt: 'name' in: aValue) ifNil: [ ^ nil ].
	messages := (self listAt: 'messages' in: aValue) collect: [ :each | (self messageIn: each) ifNil: [ ^ nil ] ].
	^ (MCPTextPrompt named: promptName)
		  title: (self textAt: 'title' in: aValue);
		  description: (self textAt: 'description' in: aValue);
		  arguments:
			  ((self listAt: 'arguments' in: aValue) collect: [ :each | self argumentIn: each ] thenReject: [ :each | each isNil ]);
		  messages: messages;
		  yourself
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> resourceIn: aValue [
	"The resource an entry of the resources' add list defines: its text, or else the file its file: URI names, which an absolute path names too. Nil when it has no URI, or neither a text nor a file."

	| uri text |
	aValue isDictionary ifFalse: [ ^ nil ].
	uri := (self nameAt: 'uri' in: aValue) ifNil: [ ^ nil ].
	text := self textAt: 'text' in: aValue.
	^ (text
		   ifNil: [ MCPFileResource uri: ((self fileUriFor: uri) ifNil: [ ^ nil ]) ]
		   ifNotNil: [ MCPTextResource uri: uri text: text ])
		  name: (self nameAt: 'name' in: aValue);
		  title: (self textAt: 'title' in: aValue);
		  description: (self textAt: 'description' in: aValue);
		  mimeType: (self nameAt: 'mimeType' in: aValue);
		  yourself
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> textAt: aKey in: aDictionary [
	"The text aDictionary holds under aKey, as textIn: reads it."

	^ self textIn: (aDictionary at: aKey ifAbsent: [ nil ])
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> textIn: aValue [
	"aValue as a text, as written, or nil when it is no string."

	aValue isString ifFalse: [ ^ nil ].
	^ aValue
]

{ #category : 'private - reading' }
MCPUserConfiguration class >> toolChoiceIn: aSection [
	"The choice of tools a section gives."

	aSection isDictionary ifFalse: [ ^ MCPToolChoice none ].
	^ MCPToolChoice
		  advertise: (self namesAt: 'advertise' in: aSection)
		  unadvertise: (self namesAt: 'unadvertise' in: aSection)
		  remove: (self namesAt: 'remove' in: aSection)
]

{ #category : 'accessing' }
MCPUserConfiguration >> prompts [
	"The choice of prompts, an MCPCatalogChoice."

	^ prompts
]

{ #category : 'accessing' }
MCPUserConfiguration >> resources [
	"The choice of resources, an MCPCatalogChoice."

	^ resources
]

{ #category : 'initialization' }
MCPUserConfiguration >> setTools: aToolChoice prompts: aPromptChoice resources: aResourceChoice [

	tools := aToolChoice.
	prompts := aPromptChoice.
	resources := aResourceChoice
]

{ #category : 'accessing' }
MCPUserConfiguration >> tools [
	"The choice of tools, an MCPToolChoice."

	^ tools
]
