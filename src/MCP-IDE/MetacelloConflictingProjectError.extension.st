Extension { #name : 'MetacelloConflictingProjectError' }

{ #category : '*MCP-IDE' }
MetacelloConflictingProjectError >> mcpAddToolErrorDetailsTo: aDictionary [
	"Say how to load either version. onConflictUseIncoming alone can leave the baseline the image holds, whose packages the incoming version may not have: get reads the incoming baseline, and ignoreImage takes the one of a project it depends on too, but on Pharo 13 and before."

	aDictionary
		at: #note
		put:
		'The image holds this project from another repository or at another version. To load the incoming version over it, send onConflictUseIncoming; ignoreImage; get before load. To keep the version the image holds, send onConflictUseLoaded instead.'.
	^ aDictionary
]
