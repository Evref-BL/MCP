Extension { #name : 'MCPAttachedRepository' }

{ #category : '*MCP-IDE-Compatibility-Before14' }
MCPAttachedRepository >> mcVersionFor: anIceVersion [
	"Before Pharo 14, each package read from a commit is also written to the package cache, which Iceberg never reads. Nothing is written for this repository: it takes time, and it fails for a class that a later Pharo initializes and that this image knows under another name."

	| version |
	MCCacheRepository disableCacheDuring: [ version := super mcVersionFor: anIceVersion ].
	^ version
]
