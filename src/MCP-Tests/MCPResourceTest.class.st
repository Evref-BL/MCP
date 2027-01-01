"
Tests the resource half of the protocol: listing, reading, templates, and the capability that follows from what the server holds.
"
Class {
	#name : 'MCPResourceTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Resources',
	#package : 'MCP-Tests',
	#tag : 'Resources'
}

{ #category : 'tests' }
MCPResourceTest >> testAFileResourceReadsItsFileAtEachRead [
	"So that an edit shows at once. A file that is missing is a resource not found, though the resource is listed: the file may come later."

	| directory file resource server |
	directory := FileLocator temp asFileReference / ('mcp-file-resource-' , UUID new asString).
	directory ensureCreateDirectory.
	file := directory / 'conventions.md'.
	[
		resource := (MCPFileResource uri: file asZnUrl printString)
			            mimeType: 'text/markdown';
			            yourself.
		server := self mcpWithoutObservabilityExport.
		server onlyResources: { resource }.
		self
			assert: ((server rpcResourcesList at: #resources) collect: [ :each | each at: #name ] as: Array)
			equals: #( 'conventions.md' ).
		self should: [ server rpcResourceRead: resource uri ] raise: MCPResourceNotFound.
		file writeStreamDo: [ :stream | stream nextPutAll: 'First.' ].
		self assert: (((server rpcResourceRead: resource uri) at: #contents) first at: #text) equals: 'First.'.
		file ensureDelete.
		file writeStreamDo: [ :stream | stream nextPutAll: 'Second.' ].
		self assert: (((server rpcResourceRead: resource uri) at: #contents) first at: #text) equals: 'Second.'.
		self assert: (((server rpcResourceRead: resource uri) at: #contents) first at: #mimeType) equals: 'text/markdown' ] ensure: [
		directory ensureDeleteAll ]
]

{ #category : 'tests' }
MCPResourceTest >> testAFileResourceTakesAURIWrittenByHand [
	"A user writes a file's URI as its path reads: an accented letter, a space, a # or a ?, a % that starts no escape, each stands for itself. The resource is listed under the escaped URI, which a client may normalize the URI it reads with to, and an escape decodes. Windows takes no ? in a file name."

	| directory names server |
	directory := FileLocator temp asFileReference / ('mcp-file-resource-' , UUID new asString).
	directory ensureCreateDirectory.
	server := self mcpWithoutObservabilityExport.
	names := {
		         'conventions-équipe.md'.
		         '100%.md'.
		         (OSPlatform current isWindows
			          ifTrue: [ 'a b#c.md' ]
			          ifFalse: [ 'a b#c?.md' ]).
		         'a^b[c].md' }.
	[
		names do: [ :each |
				| resource |
				directory / each writeStreamDo: [ :stream | stream nextPutAll: each ].
				resource := MCPFileResource uri: (self uriWrittenByHandFor: directory / each).
				self assert: resource uri equals: (directory / each) asZnUrl printString.
				self assert: resource uri isAsciiString.
				self assert: resource name equals: each.
				server onlyResources: { resource }.
				self assert: (((server rpcResourceRead: (directory / each) asZnUrl printString) at: #contents) first at: #text) equals: each ].
		self
			assert: (MCPFileResource uri: (directory / 'conventions-équipe.md') asZnUrl printString) uri
			equals: (directory / 'conventions-équipe.md') asZnUrl printString ] ensure: [ directory ensureDeleteAll ]
]

{ #category : 'tests' }
MCPResourceTest >> testAResourceIsListedInTheFormAClientSendsBack [
	"A client may normalize the URI it reads a resource with, as the Python SDK does, and must find the resource under it. A URI is listed escaped; a file: URI also loses its host and its dot segments, and its scheme is lowercase."

	self assert: (MCPTextResource uri: 'notes://conventions-équipe' text: '') uri equals: 'notes://conventions-%C3%A9quipe'.
	self assert: (MCPTextResource uri: 'notes://100%25' text: '') uri equals: 'notes://100%25'.
	#( 'file://localhost/data/notes/x.md' 'file:///data/notes/../notes/x.md' 'file:///data/./notes/x.md' 'FILE:///data/notes/x.md' )
		do: [ :each | self assert: (MCPFileResource uri: each) uri equals: '/data/notes/x.md' asFileReference asZnUrl printString ]
]

{ #category : 'tests' }
MCPResourceTest >> testATextResourceAnswersItsText [
	"Its name is its URI unless it is given one, and nothing it was not given is sent."

	| resource |
	resource := MCPTextResource uri: 'notes://team' text: 'Agreed.'.
	self assert: resource asJRPCJSON equals: {
			(#uri -> 'notes://team').
			(#name -> 'notes://team') } asDictionary.
	self assert: (resource readContents collect: [ :each | each asJRPCJSON ]) equals: { {
			(#uri -> 'notes://team').
			(#text -> 'Agreed.') } asDictionary }.
	resource
		name: 'team';
		mimeType: 'text/plain'.
	self assert: (resource asJRPCJSON at: #name) equals: 'team'.
	self assert: (resource readContents first asJRPCJSON at: #mimeType) equals: 'text/plain'
]

{ #category : 'tests' }
MCPResourceTest >> testCapabilitiesLeaveOutResourcesWhenThereAreNone [
	"A capability for an empty catalog promises methods that would answer nothing."

	| capabilities |
	capabilities := (self mcpWithoutObservabilityExport
		                 onlyResources: #(  );
		                 yourself) advertisedCapabilities asJRPCJSON.
	self deny: (capabilities includesKey: #resources).
	self assert: (capabilities includesKey: #tools)
]

{ #category : 'tests' }
MCPResourceTest >> testImageMetadataResourceReadsAsJSON [

	| contents parsed |
	contents := (self mcpWithoutObservabilityExport rpcResourceRead: MCPImageMetadataResource resourceUri) at: #contents.
	self assert: contents size equals: 1.
	self assert: (contents first at: #mimeType) equals: 'application/json'.
	self assert: (contents first at: #uri) equals: MCPImageMetadataResource resourceUri.
	parsed := STONJSON fromString: (contents first at: #text).
	self assert: (parsed at: 'runtimeVersion') equals: SystemVersion current version.
	self assert: (parsed at: 'majorVersion') equals: SystemVersion current major
]

{ #category : 'tests' }
MCPResourceTest >> testResourcesListAnswersTheRegisteredResources [

	| response |
	response := self handleJSON: '{"jsonrpc":"2.0","id":1,"method":"resources/list"}'.
	self assert: (response includesSubstring: '"resources":').
	self assert: (response includesSubstring: MCPImageMetadataResource resourceUri)
]

{ #category : 'tests' }
MCPResourceTest >> testResourcesListEntriesCarryTheRequiredFields [
	"Only uri and name are required of a resource, and nothing optional may be sent as null."

	(self mcpWithoutObservabilityExport rpcResourcesList at: #resources) do: [ :each |
			self assert: (each includesKey: #uri).
			self assert: (each includesKey: #name).
			self deny: (each values includes: nil) ]
]

{ #category : 'tests' }
MCPResourceTest >> testResourcesReadAnswersResourceNotFoundWhenTheUriIsUnknown [
	"The spec gives resource-not-found its own code rather than folding it into invalid params, and asks for the URI in the error data."

	| response |
	response := self handleJSON: '{"jsonrpc":"2.0","id":1,"method":"resources/read","params":{"uri":"pharo://missing"}}'.
	self assert: (response includesSubstring: '"code":-32002').
	self assert: (response includesSubstring: '"message":"Resource not found"').
	self assert: (response includesSubstring: '"uri":"pharo://missing"')
]

{ #category : 'tests' }
MCPResourceTest >> testResourcesTemplatesListReturnsEmptyTemplateList [

	| response |
	response := self handleJSON: '{"jsonrpc":"2.0","id":1,"method":"resources/templates/list"}'.
	self assert: (response includesSubstring: '"result":{"resourceTemplates":[]}')
]

{ #category : 'tests' }
MCPResourceTest >> testTemplateRefusesAUriOfAnotherShape [

	| mcp |
	mcp := self mcpWithoutObservabilityExport.
	mcp addResource: MCPResourceTemplateTestFixture.
	self should: [ mcp rpcResourceRead: 'pharo://farewell/world' ] raise: MCPResourceNotFound
]

{ #category : 'tests' }
MCPResourceTest >> testTemplateResolvesOneOfItsUris [

	| mcp contents |
	mcp := self mcpWithoutObservabilityExport.
	mcp addResource: MCPResourceTemplateTestFixture.
	contents := (mcp rpcResourceRead: 'pharo://greeting/world') at: #contents.
	self assert: (contents first at: #text) equals: 'Hello, world!'
]

{ #category : 'tests' }
MCPResourceTest >> testTemplatesListSeparatelyFromResources [

	| mcp |
	mcp := self mcpWithoutObservabilityExport.
	mcp addResource: MCPResourceTemplateTestFixture.
	(mcp rpcResourcesList at: #resources) do: [ :each |
		self deny: (each at: #uri) equals: MCPResourceTemplateTestFixture resourceUriTemplate ].
	self assert: ((mcp rpcResourcesTemplateList at: #resourceTemplates) anySatisfy: [ :each |
			 (each at: #uriTemplate) = MCPResourceTemplateTestFixture resourceUriTemplate ])
]

{ #category : 'private' }
MCPResourceTest >> uriWrittenByHandFor: aFile [
	"The path after file:// with nothing escaped. A path with a drive takes a slash before it."

	^ 'file:///' , ('/' join: aFile path segments)
]
