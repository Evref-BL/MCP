"
What MCP does the way Pharo 10 and later let it, under the selectors Zinc answers itself on Pharo 9. The baseline loads this package from Pharo 10 on.
"
Class {
	#name : 'ManifestMCPCompatibilityFrom10',
	#superclass : 'PackageManifest',
	#category : 'MCP-Compatibility-From10-Manifest',
	#package : 'MCP-Compatibility-From10',
	#tag : 'Manifest'
}

{ #category : 'formatting' }
ManifestMCPCompatibilityFrom10 class >> formatter [

	^ ManifestBaselineOfMCP formatter
]
