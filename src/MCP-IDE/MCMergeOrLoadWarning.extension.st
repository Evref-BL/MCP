Extension { #name : 'MCMergeOrLoadWarning' }

{ #category : '*MCP-IDE' }
MCMergeOrLoadWarning >> mcpDefaultAction [
	"Monticello asks a person whether to load over the image's unsaved changes, merge them, or cancel, and a tool call has none: Pharo 14 opens its dialog even in a headless image, and the call waits out its time limit. Nil cancels the step loading those packages, which is what Pharo 15 comes to with nobody to ask, since it fails like any warning nobody handles, and what an unhandled warning comes to under a tool. The image keeps its changes. When it had none before the call, true loads the packages: left out, they would lack each class that the load took from them for another package."

	^ self mcpWouldLoseWork
		  ifTrue: [ nil ]
		  ifFalse: [ true ]
]

{ #category : '*MCP-IDE' }
MCMergeOrLoadWarning >> mcpPackageNames [
	"Pharo 9 has no versions accessor, so I read the variable."

	^ (versions collect: [ :each | each package name ] as: Array) sort
]

{ #category : '*MCP-IDE' }
MCMergeOrLoadWarning >> mcpResumedDescription [
	"My text announces what loading would lose, and resumed by a tool I say what was done instead. When I cancel, only the step loading the packages I name is left out: the rest of the load goes on, a Metacello load with its other packages."

	| names pronoun |
	names := self mcpPackageNames.
	pronoun := names size = 1
		           ifTrue: [ 'it' ]
		           ifFalse: [ 'them' ].
	^ String streamContents: [ :stream |
			  stream << self class name << ': '.
			  self mcpWouldLoseWork
				  ifTrue: [
						  stream << 'Did not load ' << (', ' join: names) << ': loading ' << pronoun
						  << ' would lose the image''s unsaved changes to ' << pronoun
						  << '. The rest of the load went on, without the packages loaded together with ' << pronoun
						  << '. To load over the changes, handle MCMergeOrLoadWarning with load.' ]
				  ifFalse: [
						  stream << 'Loaded ' << (', ' join: names) << ' over what changed in ' << pronoun
						  << ' during this call: there was no unsaved change before it.' ] ]
]

{ #category : '*MCP-IDE' }
MCMergeOrLoadWarning >> mcpWouldLoseWork [
	"A load marks a package as changed when another package takes a class from it. Only a package with changes from before the call holds work."

	^ versions anySatisfy: [ :each | MCPChangedPackages mayHoldWork: each package ]
]
