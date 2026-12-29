"
Before Pharo 13, a deprecated name rewrites the method that sends it before it signals anything, so that no handler can prevent it. Only the setting of the image does, Deprecation class>>activateTransformations. I turn it off while a tool runs the code of its caller, and back on when the last of the calls that run at the same time has ended.

What the code sets in between holds until then. A process that the code leaves running after the call is not covered. An export names what such a process made Pharo rewrite.

	MCPSenderRewritingSwitch offDuring: [ self runTheCode ]
"
Class {
	#name : 'MCPSenderRewritingSwitch',
	#superclass : 'Object',
	#classInstVars : [
		'calls',
		'mutex',
		'wasActive'
	],
	#category : 'MCP-IDE-Compatibility-Before13',
	#package : 'MCP-IDE-Compatibility-Before13'
}

{ #category : 'private' }
MCPSenderRewritingSwitch class >> beginCall [
	"Answer whether the code of a call around this one had turned the setting on. The first call keeps what the image has."

	| isActive |
	isActive := Deprecation activateTransformations.
	Deprecation activateTransformations: false.
	calls := self calls + 1.
	calls > 1 ifTrue: [ ^ isActive ].
	wasActive := isActive.
	^ false
]

{ #category : 'accessing' }
MCPSenderRewritingSwitch class >> calls [
	"How many calls run code now."

	^ calls ifNil: [ calls := 0 ]
]

{ #category : 'private' }
MCPSenderRewritingSwitch class >> endCallRestoring: wasTurnedOn [
	"The last call to end puts back what the image had, and any other what the code around it had set. A setting that was off stays as the code left it."

	calls := self calls - 1.
	(calls = 0
		 ifTrue: [ wasActive ]
		 ifFalse: [ wasTurnedOn ]) ifTrue: [ Deprecation activateTransformations: true ]
]

{ #category : 'accessing' }
MCPSenderRewritingSwitch class >> mutex [

	^ mutex ifNil: [ mutex := Mutex new ]
]

{ #category : 'executing' }
MCPSenderRewritingSwitch class >> offDuring: aBlock [

	| wasTurnedOn |
	wasTurnedOn := nil.
	^ [
	  self mutex critical: [ wasTurnedOn := self beginCall ].
	  aBlock value ] ensure: [ wasTurnedOn ifNotNil: [ self mutex critical: [ self endCallRestoring: wasTurnedOn ] ] ]
]
