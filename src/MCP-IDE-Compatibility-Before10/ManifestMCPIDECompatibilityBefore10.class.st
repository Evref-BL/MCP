"
What MCP-IDE needs on Pharo 9, whose refactoring that removes an argument cannot be told the selector it leaves: MCPRemoveParameterRefactoring can. It also answers the rule a size compared to 0 breaks under its Pharo 9 name, ReConsistencyCheckRule, and installs a recorded class definition by evaluating it. The baseline loads this package only before Pharo 10.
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
