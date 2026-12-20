"
What MCP-IDE does the way Pharo 10 and later let it: the refactoring that removes an argument is told the selector it leaves, and the rule a size compared to 0 breaks has its Pharo 10 name, ReUseIsEmptyNotSizeRule. The baseline loads this package from Pharo 10 on.
"
Class {
	#name : 'ManifestMCPIDECompatibilityFrom10',
	#superclass : 'PackageManifest',
	#category : 'MCP-IDE-Compatibility-From10-Manifest',
	#package : 'MCP-IDE-Compatibility-From10',
	#tag : 'Manifest'
}

{ #category : 'formatting' }
ManifestMCPIDECompatibilityFrom10 class >> formatter [

	^ ManifestBaselineOfMCP formatter
]
