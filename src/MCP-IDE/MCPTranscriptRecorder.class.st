"
I stand in for Transcript while an evaluation runs, so its caller, who cannot see a Transcript window, gets back what it wrote there. Every write also goes on to the Transcript I replaced, through nextPutAll: and the message that ends a line in its version of Pharo.

The code reads what it wrote through contents, at most limit characters, with line ends as line feeds. The caller gets shownContents, which is short enough for an answer: my digest when the code wrote more than that.

Afterwards I put the Transcript back only if I am still the one installed. When two evaluations overlap, the one that finishes last may be holding the other's recorder as the Transcript it replaced; a finished recorder is not put back, the Transcript it replaced is.
"
Class {
	#name : 'MCPTranscriptRecorder',
	#superclass : 'Object',
	#instVars : [
		'replaced',
		'contents',
		'limit',
		'truncated',
		'finished',
		'digest',
		'unrecorded'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPTranscriptRecorder class >> limit: anInteger [

	^ self new limit: anInteger
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> << anObject [

	self nextPutAll: anObject asString
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> clear [

	contents := WriteStream on: String new.
	truncated := false.
	digest := MCPTranscriptDigest new
]

{ #category : 'accessing' }
MCPTranscriptRecorder >> contents [

	^ contents contents
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> cr [

	self record: (String with: Character lf).
	self forwardNewLine
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> crShow: anObject [

	self
		cr;
		show: anObject
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> critical: aBlock [

	^ aBlock value
]

{ #category : 'accessing' }
MCPTranscriptRecorder >> digest [
	"A recorder at work while MCP is upgraded has none yet, so it is made from what I hold."

	^ digest ifNil: [
			  digest := MCPTranscriptDigest new
				            add: self contents;
				            yourself ]
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> display: anObject [

	self nextPutAll: anObject displayString
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> endEntry [

	replaced endEntry
]

{ #category : 'recording' }
MCPTranscriptRecorder >> finish [

	finished := true.
	(self class environment at: #Transcript) == self ifTrue: [
		self class environment at: #Transcript put: replaced mcpTranscriptToRestore ]
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> flush [

	replaced endEntry
]

{ #category : 'private' }
MCPTranscriptRecorder >> foldedContents [

	| lines |
	lines := OrderedCollection new.
	self contents lines withIndexDo: [ :each :index |
			(lines isNotEmpty and: [ lines last text = each ])
				ifTrue: [ lines last writtenAt: index ]
				ifFalse: [ lines add: (MCPTranscriptLine text: each writtenAt: index) ] ].
	^ String lf join: (lines collect: [ :each | each shownTextInARow ])
]

{ #category : 'initialization' }
MCPTranscriptRecorder >> initialize [

	super initialize.
	finished := false.
	self clear
]

{ #category : 'testing' }
MCPTranscriptRecorder >> isShownCut [
	"Whether shownContents lacks something written, not even shown once."

	^ self needsDigest and: [ self digest isCut ]
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> lf [

	self cr
]

{ #category : 'initialization' }
MCPTranscriptRecorder >> limit: anInteger [

	limit := anInteger
]

{ #category : 'accessing' }
MCPTranscriptRecorder >> mcpTranscriptToRestore [

	^ finished
		  ifTrue: [ replaced mcpTranscriptToRestore ]
		  ifFalse: [ self ]
]

{ #category : 'testing' }
MCPTranscriptRecorder >> needsDigest [

	^ truncated or: [ contents position > self digest limit ]
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> newLine [

	self cr
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> nextPut: aCharacter [

	self nextPutAll: (String with: aCharacter)
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> nextPutAll: aCollection [
	"Any collection of characters, or a stream on them, as a stream takes."

	| string |
	string := aCollection isString
		          ifTrue: [ aCollection ]
		          ifFalse: [ String streamContents: [ :stream | stream nextPutAll: aCollection ] ].
	self record: string.
	replaced nextPutAll: string
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> print: anObject [

	self nextPutAll: (String streamContents: [ :stream | stream print: anObject ])
]

{ #category : 'recording' }
MCPTranscriptRecorder >> record: aString [

	| room |
	Processor activeProcess == unrecorded ifTrue: [ ^ self ].
	self digest add: aString.
	digest isBehind ifTrue: [ digest := digest settled ].
	room := limit - contents position.
	room >= aString size ifTrue: [ ^ contents nextPutAll: aString ].
	truncated := true.
	room > 0 ifTrue: [ contents nextPutAll: (aString first: room) ]
]

{ #category : 'recording' }
MCPTranscriptRecorder >> recordDuring: aBlock [

	replaced := self class environment at: #Transcript.
	self class environment at: #Transcript put: self.
	^ aBlock ensure: [ self finish ]
]

{ #category : 'recording' }
MCPTranscriptRecorder >> recordingAgainDuring: aBlock [
	"Within withoutRecordingDuring:, for code of the caller that runs there."

	| previous |
	previous := unrecorded.
	unrecorded := nil.
	^ aBlock ensure: [ unrecorded := previous ]
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> show: anObject [

	self nextPutAll: anObject asString
]

{ #category : 'accessing' }
MCPTranscriptRecorder >> shownContents [
	"What was written, as an answer shows it: as it is while that is short, but for a line repeated in a row, and my digest of it otherwise."

	^ self needsDigest
		  ifTrue: [ self digest text ]
		  ifFalse: [ self foldedContents ]
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> space [

	self nextPut: Character space
]

{ #category : 'streaming' }
MCPTranscriptRecorder >> tab [

	self nextPut: Character tab
]

{ #category : 'recording' }
MCPTranscriptRecorder >> withoutRecordingDuring: aBlock [
	"What this process writes while aBlock runs goes on to the Transcript I replaced, and nowhere else."

	| previous |
	previous := unrecorded.
	unrecorded := Processor activeProcess.
	^ aBlock ensure: [ unrecorded := previous ]
]
