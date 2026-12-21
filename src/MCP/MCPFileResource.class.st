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
MCPFileResource class >> canonical: aFileUri [
	"aFileUri as its file's asZnUrl prints it: escaped, with no host, no dot segment and a lowercase scheme, as a client that normalizes URIs sends it back. A URI that names no file stays as written, escaped."

	| escaped |
	escaped := self escaped: aFileUri.
	^ [ (ZnUrl fromString: escaped) asFileReference asZnUrl printString ]
		  on: Error
		  do: [ :error | error return: escaped ]
]

{ #category : 'instance creation' }
MCPFileResource class >> uri: aFileUri [
	"A URI written by hand may hold raw what a URI escapes, such as a letter outside ASCII or a space: each stands for itself. The resource is filed and listed under the URI in the form a client sends back (canonical:)."

	^ self uri: (self canonical: aFileUri) text: nil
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
