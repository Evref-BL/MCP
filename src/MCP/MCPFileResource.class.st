"
A text resource whose text is the file its file: URI names, read at each read so that an edit shows at once. Its name is the file's name unless it is given one. A file that is missing, or cannot be read, is a resource not found; the resource is listed all the same, since the file may come later.

	mcp addResource: ((MCPFileResource uri: 'file:///Users/me/conventions.md')
		mimeType: 'text/markdown';
		yourself)
"
Class {
	#name : 'MCPFileResource',
	#superclass : 'MCPTextResource',
	#category : 'MCP-Resources',
	#package : 'MCP',
	#tag : 'Resources'
}

{ #category : 'private' }
MCPFileResource class >> escaped: aUri [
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
MCPFileResource class >> isRaw: aCharacter at: anIndex in: aUri [
	"Whether the character at anIndex of aUri is one a URI escapes in a path."

	aCharacter = $% ifFalse: [
		^ ('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~!$&''()*+,;=:@/' includes: aCharacter) not ].
	^ anIndex + 2 > aUri size or: [
		  ((aUri copyFrom: anIndex + 1 to: anIndex + 2) allSatisfy: [ :each | '0123456789ABCDEFabcdef' includes: each ]) not ]
]

{ #category : 'instance creation' }
MCPFileResource class >> uri: aFileUri [
	"A URI written by hand may hold raw what a URI escapes, such as a letter outside ASCII or a space: each stands for itself. The resource is filed and listed under the escaped URI, since a client may normalize the URI it reads with, and must find the resource under it."

	^ self uri: (self escaped: aFileUri) text: nil
]

{ #category : 'accessing' }
MCPFileResource >> file [
	"The file the URI names."

	^ (ZnUrl fromString: self uri) asFileReference
]

{ #category : 'metadata' }
MCPFileResource >> name [

	^ name ifNil: [
			  [ self file basename ]
				  on: Error
				  do: [ :error | error return: self uri ] ]
]

{ #category : 'reading' }
MCPFileResource >> readContents [

	^ self textContents: ([ MCPUserSettings textOf: self file ]
			   on: Error
			   do: [ :error | ^ MCPResourceNotFound signalForUri: self uri ])
]
