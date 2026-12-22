"
The public selectors MCP 4 released and then deprecated, as extensions of the classes that held them. Each says what replaces it, and rewrites its sender where a rewrite can. MCP 5 deletes this package.
"
Class {
	#name : 'ManifestMCPDeprecated4',
	#superclass : 'PackageManifest',
	#category : 'MCP-Deprecated4-Manifest',
	#package : 'MCP-Deprecated4',
	#tag : 'Manifest'
}

{ #category : 'formatting' }
ManifestMCPDeprecated4 class >> formatter [

	^ ManifestBaselineOfMCP formatter
]
