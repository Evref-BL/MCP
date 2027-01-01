"
A user's configuration of every server, read from config.json in MCP's folder of their configuration: the choice it gives each catalog, how leniently it is read, and tools.json, which gives the tools when config.json does not.
"
Class {
	#name : 'MCPUserConfigurationTest',
	#superclass : 'TestCase',
	#instVars : [
		'directory'
	],
	#category : 'MCP-Tests-Server',
	#package : 'MCP-Tests',
	#tag : 'Server'
}

{ #category : 'private' }
MCPUserConfigurationTest >> configurationOf: aString [
	"The configuration a config.json holding aString gives, or no config.json when aString is nil."

	aString ifNotNil: [ self write: aString to: 'config.json' ].
	^ MCPUserConfiguration of: self settings
]

{ #category : 'running' }
MCPUserConfigurationTest >> setUp [

	super setUp.
	directory := FileLocator temp asFileReference / ('mcp-user-configuration-' , UUID new asString).
	directory ensureCreateDirectory
]

{ #category : 'private' }
MCPUserConfigurationTest >> settings [
	"User settings whose configuration folder is this test's directory."

	^ MCPUserSettings withEnvironment: (Dictionary newFrom: { ('XDG_CONFIG_HOME' -> directory fullName) })
]

{ #category : 'running' }
MCPUserConfigurationTest >> tearDown [

	directory ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testAPromptIsReadLeniently [
	"A lone argument name, a lone message, a plain text for a user's message, a role in capitals, blanks around a name. An entry that makes no sense is left out: no name, a blank one, a message of another role or with no text, a value that is not an object."

	| prompts |
	prompts := (self configurationOf: '{ "prompts": { "add": [
		{ "name": " review ", "arguments": "class", "messages": "Review {{class}}." },
		{ "name": "explain", "arguments": [ { "name": "topic", "required": "yes" } ], "messages": [ { "role": "Assistant", "text": "Ask me." }, { "text": "Explain {{topic}}." } ] },
		{ "messages": [ "No name." ] },
		{ "name": "  " },
		{ "name": "system", "messages": [ { "role": "system", "text": "Be brief." } ] },
		{ "name": "untexted", "messages": [ { "role": "user" } ] },
		"review" ] } }') prompts added.
	self assert: (prompts collect: [ :each | each name ]) equals: #( 'review' 'explain' ).
	self assert: (prompts first arguments collect: [ :each | each name ]) equals: #( 'class' ).
	self deny: prompts first arguments first isRequired.
	self assert: prompts first messages equals: { ('user' -> 'Review {{class}}.') }.
	self deny: prompts second arguments first isRequired.
	self assert: prompts second messages equals: {
			('assistant' -> 'Ask me.').
			('user' -> 'Explain {{topic}}.') }
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testAResourceIsReadLeniently [
	"A lone entry for a list, an absolute path for its file's URI, a text that wins over a file. An entry that makes no sense is left out: no URI, a URI that names no file and has no text, a URI that cannot be escaped, such as one holding half a surrogate pair, which Python writes for a file name that is not UTF-8, a value that is not an object."

	| file resources |
	file := directory / 'conventions.md'.
	resources := (self configurationOf:
		              (STONJSON toString:
			               { ('resources' -> { ('add' -> { ('uri' -> file fullName) } asDictionary) } asDictionary) } asDictionary))
		             resources added.
	self assert: (resources collect: [ :each | each class ]) equals: { MCPFileResource }.
	self assert: resources first uri equals: file asZnUrl printString.
	resources := (self configurationOf: '{ "resources": { "add": [
		{ "uri": "file:///tmp/notes.md", "text": "Given here." },
		{ "text": "No URI." },
		{ "uri": "notes://team" },
		{ "uri": "relative/notes.md" },
		{ "uri": "file:///tmp/caf\udce9.md" },
		"notes://team" ] } }') resources added.
	self assert: (resources collect: [ :each | each class ]) equals: { MCPTextResource }.
	self assert: resources first readContents first text equals: 'Given here.'
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testAStarNamesEveryEntry [

	| configuration |
	configuration := self configurationOf:
		                 '{ "tools": { "advertise": "*" }, "prompts": { "remove": "*" }, "resources": { "remove": ["*"] } }'.
	self assert: (configuration tools advertisesToolNamed: 'repository_search' byDefault: false).
	self assert: (configuration tools advertisesToolNamed: 'class_get' byDefault: true).
	self assert: (configuration prompts removes: 'review').
	self assert: (configuration resources removes: 'pharo://image/metadata')
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testTheFileGivesEachCatalogItsChoice [

	| configuration prompt resources |
	configuration := self configurationOf: '{
		"tools": { "remove": ["evaluate"], "advertise": ["test_coverage_run"], "unadvertise": ["critique_run"] },
		"prompts": { "remove": ["old_prompt"], "add": [ { "name": "review", "title": "Review", "description": "Review one class.",
			"arguments": [ { "name": "class", "description": "The class.", "required": true } ],
			"messages": [ { "role": "user", "text": "Review {{class}}." }, { "role": "assistant", "text": "Which aspect?" } ] } ] },
		"resources": { "remove": ["pharo://image/metadata"], "add": [
			{ "uri": "notes://team", "name": "team", "title": "Team notes", "description": "What the team agreed.", "mimeType": "text/plain", "text": "Tests are named after behaviour." },
			{ "uri": "file:///tmp/conventions.md" } ] } }'.
	self assert: (configuration tools removes: 'evaluate').
	self assert: (configuration tools advertisesToolNamed: 'test_coverage_run' byDefault: false).
	self deny: (configuration tools advertisesToolNamed: 'critique_run' byDefault: true).
	self assert: (configuration prompts removes: 'old_prompt').
	self deny: (configuration prompts removes: 'review').
	self assert: configuration prompts added size equals: 1.
	prompt := configuration prompts added first.
	self assert: prompt name equals: 'review'.
	self assert: prompt title equals: 'Review'.
	self assert: prompt description equals: 'Review one class.'.
	self assert: (prompt arguments collect: [ :each | each name ]) equals: #( 'class' ).
	self assert: prompt arguments first description equals: 'The class.'.
	self assert: prompt arguments first isRequired.
	self assert: prompt messages equals: {
			('user' -> 'Review {{class}}.').
			('assistant' -> 'Which aspect?') }.
	self assert: (configuration resources removes: 'pharo://image/metadata').
	resources := configuration resources added.
	self assert: (resources collect: [ :each | each class ]) equals: {
			MCPTextResource.
			MCPFileResource }.
	self assert: resources first uri equals: 'notes://team'.
	self assert: resources first name equals: 'team'.
	self assert: resources first title equals: 'Team notes'.
	self assert: resources first description equals: 'What the team agreed.'.
	self assert: resources first mimeType equals: 'text/plain'.
	self assert: resources first readContents first text equals: 'Tests are named after behaviour.'.
	self assert: resources second uri equals: 'file:///tmp/conventions.md'
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testTheFilesAreInMCPsConfigurationFolder [

	| home |
	home := FileLocator home asFileReference.
	self
		assert: ((MCPUserSettings withEnvironment: (Dictionary newFrom: { ('XDG_CONFIG_HOME' -> '/config') })) fileNamed: 'config.json')
		equals: '/config/pharo-mcp/config.json' asFileReference.
	self
		assert:
		((MCPUserSettings withEnvironment: (Dictionary newFrom: { ('XDG_CONFIG_HOME' -> 'relative') })) fileNamed: 'config.json')
		equals: home / '.config' / 'pharo-mcp' / 'config.json'.
	self
		assert: (((MCPUserSettings withEnvironment: (Dictionary newFrom: { ('APPDATA' -> '/roaming') }))
				  windows: true;
				  yourself) fileNamed: 'config.json')
		equals: '/roaming/pharo-mcp/config.json' asFileReference
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testTheToolsSectionIsReadLeniently [
	"A single name for a list, blanks around a name, entries that are not names, and keys it does not know."

	| tools |
	tools := (self configurationOf:
		          '{ "tools": { "advertise": " test_coverage_run ", "unadvertise": ["critique_run", 3, null, ""], "remove": " evaluate ", "comment": "mine" }, "comment": "mine" }')
		         tools.
	self assert: (tools advertisesToolNamed: 'test_coverage_run' byDefault: false).
	self deny: (tools advertisesToolNamed: 'critique_run' byDefault: true).
	self assert: (tools advertisesToolNamed: 'class_get' byDefault: true).
	self assert: (tools removes: 'evaluate')
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testToolsJsonGivesTheToolsWhenTheConfigurationHasNone [
	"tools.json, which earlier releases read, still gives the tools section, but only when config.json has none: two files giving one choice would have to be merged."

	self write: '{ "unadvertise": ["critique_run"], "remove": ["evaluate"] }' to: 'tools.json'.
	self assert: ((self configurationOf: nil) tools removes: 'evaluate').
	self assert: ((self configurationOf: '{ "prompts": { "remove": "*" } }') tools removes: 'evaluate').
	self deny: ((self configurationOf: '{ "tools": { "remove": ["class_get"] } }') tools removes: 'evaluate').
	self assert:
		((self configurationOf: '{ "tools": { "remove": ["class_get"] } }') tools advertisesToolNamed: 'critique_run' byDefault: true)
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testWithoutAHomeNothingIsRead [
	"HOME may be unset, as in a service or a container: then there is no file to read."

	| settings configuration |
	settings := (MCPUserSettings withEnvironment: Dictionary new)
		            home: nil;
		            yourself.
	self assert: (settings fileNamed: 'config.json') isNil.
	configuration := MCPUserConfiguration of: settings.
	self assert: (configuration tools advertisesToolNamed: 'class_get' byDefault: true).
	self assertEmpty: configuration prompts added
]

{ #category : 'tests' }
MCPUserConfigurationTest >> testWithoutAUsableFileNothingChanges [
	"No file, an empty one, one that is not JSON, JSON whose sections are not objects or hold nothing usable, and the shape of tools.json, which config.json does not take."

	#( nil '' 'not json' '[ "class_get" ]' '{ "tools": [ "class_get" ], "prompts": "review", "resources": 3 }'
	   '{ "tools": { "advertise": { "repository_search": true }, "remove": { "class_get": true } }, "prompts": { "add": "review" }, "resources": { "add": [ 3, null ] } }'
	   '{ "remove": ["class_get"], "advertise": ["repository_search"] }' ) do: [ :text |
			| configuration |
			configuration := self configurationOf: text.
			self assert: (configuration tools advertisesToolNamed: 'class_get' byDefault: true) description: text printString.
			self deny: (configuration tools advertisesToolNamed: 'repository_search' byDefault: false) description: text printString.
			self deny: (configuration tools removes: 'class_get') description: text printString.
			self assert: configuration prompts added isEmpty description: text printString.
			self assert: configuration resources added isEmpty description: text printString ]
]

{ #category : 'private' }
MCPUserConfigurationTest >> write: aString to: aFileName [
	"Write aString to the file of that name in this test's configuration folder, in place of what it held."

	| file |
	(directory / 'pharo-mcp') ensureCreateDirectory.
	file := directory / 'pharo-mcp' / aFileName.
	file ensureDelete.
	file writeStreamDo: [ :stream | stream nextPutAll: aString ]
]
