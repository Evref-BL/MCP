"
What MCP-IDE needs on Pharo 9, whose refactoring that removes an argument cannot be told the selector it leaves: MCPRemoveParameterRefactoring can. The baseline loads this package only before Pharo 10.
"
Class {
	#name : 'ManifestMCPIDECompatibilityBefore10',
	#superclass : 'PackageManifest',
	#category : 'MCP-IDE-Compatibility-Before10-Manifest',
	#package : 'MCP-IDE-Compatibility-Before10',
	#tag : 'Manifest'
}

{ #category : 'formatting' }
ManifestMCPIDECompatibilityBefore10 class >> formatter [

	^ ManifestBaselineOfMCP formatter
]
