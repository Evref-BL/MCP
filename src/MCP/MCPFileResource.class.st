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

{ #category : 'instance creation' }
MCPFileResource class >> uri: aFileUri [

	^ self uri: aFileUri text: nil
]

{ #category : 'private' }
MCPFileResource >> escapedUri [
	"The URI with every character a URI escapes escaped: a letter outside ASCII, a space, a # or a ?, which a file's URI has no use for, and a % that starts no escape."

	| encoder |
	encoder := ZnPercentEncoder new.
	^ String streamContents: [ :stream |
			  self uri doWithIndex: [ :each :index |
					  (self isRaw: each at: index)
						  ifTrue: [ stream nextPutAll: (encoder encode: each asString) ]
						  ifFalse: [ stream nextPut: each ] ] ]
]

{ #category : 'accessing' }
MCPFileResource >> file [
	"The file the URI names. A URI written by hand may hold raw what a URI escapes, such as a letter outside ASCII or a space: each stands for itself."

	^ (ZnUrl fromString: self escapedUri) asFileReference
]

{ #category : 'private' }
MCPFileResource >> isRaw: aCharacter at: anIndex [
	"Whether the character at anIndex of the URI is one a URI escapes."

	aCharacter = $% ifFalse: [ ^ aCharacter asInteger > 127 or: [ ' #?' includes: aCharacter ] ].
	^ anIndex + 2 > uri size or: [
		  ((uri copyFrom: anIndex + 1 to: anIndex + 2) allSatisfy: [ :each | '0123456789ABCDEFabcdef' includes: each ]) not ]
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
