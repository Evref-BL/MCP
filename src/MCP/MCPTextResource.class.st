"
A resource given as data rather than written as a class: a URI and its text, with an optional name, title, description and MIME type. Its name is its URI unless it is given one. A user's config.json defines resources this way (MCPUserConfiguration), and code adds one like any other resource:

	mcp addResource: ((MCPTextResource uri: 'notes://team' text: 'We name tests after the behaviour they check.')
		mimeType: 'text/plain';
		yourself)

It does not register itself: a registry holds the instances it is given.
"
Class {
	#name : 'MCPTextResource',
	#superclass : 'MCPResource',
	#instVars : [
		'uri',
		'name',
		'title',
		'description',
		'mimeType',
		'text'
	],
	#category : 'MCP-Resources',
	#package : 'MCP',
	#tag : 'Resources'
}

{ #category : 'private' }
MCPTextResource class >> escaped: aUri [
	"aUri with every character a URI escapes in a path escaped, such as a letter outside ASCII, a space, a # or a ?, and a % that starts no escape. An escape stays as it is."

	| encoder |
	encoder := ZnPercentEncoder new.
	^ String streamContents: [ :stream |
			  aUri doWithIndex: [ :each :index |
					  (self isRaw: each at: index in: aUri)
						  ifTrue: [ stream nextPutAll: (encoder encode: each asString) ]
						  ifFalse: [ stream nextPut: each ] ] ]
]

{ #category : 'private' }
MCPTextResource class >> isRaw: aCharacter at: anIndex in: aUri [
	"Whether the character at anIndex of aUri is one a URI escapes in a path."

	aCharacter = $% ifFalse: [
		^ ('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~!$&''()*+,;=:@/' includes: aCharacter) not ].
	^ anIndex + 2 > aUri size or: [
		  ((aUri copyFrom: anIndex + 1 to: anIndex + 2) allSatisfy: [ :each | '0123456789ABCDEFabcdef' includes: each ]) not ]
]

{ #category : 'metadata' }
MCPTextResource class >> resourceUri [
	"Each instance is a resource of its own, given its URI when it is made: the class names none."

	^ nil
]

{ #category : 'testing' }
MCPTextResource class >> shouldAutoRegister [
	"A resource made from data: a registry holds the instances it is given, and the class stands for no resource."

	^ false
]

{ #category : 'instance creation' }
MCPTextResource class >> uri: aUri text: aString [
	"aUri may hold raw what a URI escapes, such as a letter outside ASCII or a space: each stands for itself. The resource is filed and listed under the escaped URI, since a client may normalize the URI it reads with, and must find the resource under it."

	^ self new
		  setUri: (self escaped: aUri) text: aString;
		  yourself
]

{ #category : 'metadata' }
MCPTextResource >> description [

	^ description
]

{ #category : 'accessing' }
MCPTextResource >> description: aString [

	description := aString
]

{ #category : 'metadata' }
MCPTextResource >> mimeType [

	^ mimeType
]

{ #category : 'accessing' }
MCPTextResource >> mimeType: aString [

	mimeType := aString
]

{ #category : 'metadata' }
MCPTextResource >> name [

	^ name ifNil: [ self uri ]
]

{ #category : 'accessing' }
MCPTextResource >> name: aString [

	name := aString
]

{ #category : 'reading' }
MCPTextResource >> readContents [

	^ self textContents: text
]

{ #category : 'initialization' }
MCPTextResource >> setUri: aUri text: aString [

	uri := aUri.
	text := aString
]

{ #category : 'metadata' }
MCPTextResource >> title [

	^ title
]

{ #category : 'accessing' }
MCPTextResource >> title: aString [

	title := aString
]

{ #category : 'metadata' }
MCPTextResource >> uri [

	^ uri
]
