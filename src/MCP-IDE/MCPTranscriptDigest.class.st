"
I keep what an evaluation writes to the Transcript short enough for an answer, however much it writes.

I show each different line once, where it first came, with how many times it was written. When that is too long, I cut the longest lines. When it still is, I show the first lines, then those written last, and say how many I left out between them.

I hold a bounded number of lines. When there are more, I forget those not written for the longest time; one that comes back later is counted anew.

An evaluation may be stopped at any point, even while it adds a line. I am read before it unwinds, and may be written to after. So no writer waits for another, and lines are only added to their dictionary, which is replaced before it would grow.
"
Class {
	#name : 'MCPTranscriptDigest',
	#superclass : 'Object',
	#instVars : [
		'limit',
		'line',
		'lineSize',
		'lines',
		'written',
		'forgotten',
		'firstLines',
		'semaphore',
		'pending',
		'waiting',
		'behind'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'adding' }
MCPTranscriptDigest >> add: aString [
	"Any process may write to the Transcript, also from a timeout block that runs on top of a write it interrupted. Waiting there for that write would never end, so the string is left to it. This assignment sends no message, so no other process runs in the middle of it."

	pending := {
		           aString.
		           pending }.
	semaphore critical: [ self addPending ] ifLocked: [ behind := behind + 1 ]
]

{ #category : 'private' }
MCPTranscriptDigest >> addLine: aLine [

	lines size < self capacity ifFalse: [ self forgetLines ].
	lines at: aLine text put: aLine
]

{ #category : 'private' }
MCPTranscriptDigest >> addNow: aString [

	aString lineIndicesDo: [ :start :end :endWithLineEnd |
			self continueLineWith: aString from: start to: end.
			endWithLineEnd > end ifTrue: [ self endLine ] ]
]

{ #category : 'private' }
MCPTranscriptDigest >> addPending [
	"The last string written comes first in pending, and last in waiting. No message is sent from the test of pending to its last assignment, so an interrupted write loses no string but its own."

	| read rest ordered |
	[
		self addWaiting.
		read := pending.
		read isNil ] whileFalse: [
			rest := read.
			ordered := nil.
			[ rest isNil ] whileFalse: [
					ordered := {
						           rest first.
						           ordered }.
					rest := rest second ].
			pending == read ifTrue: [
					waiting := ordered.
					pending := nil.
					behind := 0 ] ]
]

{ #category : 'private' }
MCPTranscriptDigest >> addWaiting [

	| next |
	[ waiting isNil ] whileFalse: [
			next := waiting first.
			waiting := waiting second.
			self addNow: next ]
]

{ #category : 'accessing' }
MCPTranscriptDigest >> capacity [
	"How many different lines I hold: as many as I could show if each had one character."

	^ limit // 2
]

{ #category : 'private' }
MCPTranscriptDigest >> continueLineWith: aString from: start to: end [

	| size |
	size := end - start + 1.
	line next: (size min: self longestCut - line position) putAll: aString startingAt: start.
	lineSize := lineSize + size
]

{ #category : 'private' }
MCPTranscriptDigest >> countOf: someLines [

	^ someLines inject: 0 into: [ :sum :each | sum + each count ]
]

{ #category : 'private' }
MCPTranscriptDigest >> cutFor: someLines [
	"After how many characters to cut a line, so that there is room for all of them where possible."

	| cut |
	cut := self longestCut.
	[ cut > self shortestCut and: [ (self hasRoomFor: someLines cutAt: cut) not ] ] whileTrue: [ cut := cut * 9 // 10 ].
	^ cut max: self shortestCut
]

{ #category : 'private' }
MCPTranscriptDigest >> endLine [
	"An empty line only separates others, which I may fold or leave out."

	| ended |
	lineSize = 0 ifTrue: [ ^ self ].
	written := written + 1.
	ended := MCPTranscriptLine text: line contents fullSize: lineSize writtenAt: written.
	self startLine.
	lines at: ended text ifPresent: [ :known | known writtenAt: written ] ifAbsent: [ self addLine: ended ]
]

{ #category : 'private' }
MCPTranscriptDigest >> firstAndLastTextsOf: someLines [
	"The first lines in the order they first came, the last ones in the order they were last written."

	| first rest last omitted |
	first := self firstLinesOf: someLines.
	rest := self linesOf: someLines after: first.
	last := self startOf: rest cutAt: self shortestCut within: self halfRoom.
	omitted := forgotten + (self countOf: rest) - (self countOf: last).
	^ (self textsOf: first cutAt: self shortestCut) , { ('[{1} lines left out]' format: { omitted }) }
	  , (self textsOf: last reversed cutAt: self shortestCut)
]

{ #category : 'private' }
MCPTranscriptDigest >> firstLinesOf: someLines [
	"Once I have forgotten lines, none that came after them is a first one."

	^ self startOf: (firstLines ifNil: [ someLines ]) cutAt: self shortestCut within: self halfRoom
]

{ #category : 'private' }
MCPTranscriptDigest >> forgetLines [
	"The first lines stay, since they are shown, and so do those written last."

	| held rest recent kept |
	held := self heldLines.
	firstLines := self firstLinesOf: held.
	rest := self linesOf: held after: firstLines.
	recent := rest first: (self capacity // 2 min: rest size).
	kept := self newLines.
	firstLines , recent do: [ :each | kept at: each text put: each ].
	forgotten := forgotten + (self countOf: rest) - (self countOf: recent).
	lines := kept
]

{ #category : 'private' }
MCPTranscriptDigest >> halfRoom [
	"What the first lines may take, and the last ones, beside the note on those left out."

	^ limit - 30 // 2
]

{ #category : 'private' }
MCPTranscriptDigest >> hasRoomFor: someLines cutAt: aCut [

	^ forgotten = 0 and: [ (self startOf: someLines cutAt: aCut within: limit) size = someLines size ]
]

{ #category : 'private' }
MCPTranscriptDigest >> heldLines [
	"In the order they first came, with the line being written as the last one."

	| sorted |
	sorted := lines values sorted: [ :one :other | one firstWritten < other firstWritten ].
	^ lineSize = 0
		  ifTrue: [ sorted ]
		  ifFalse: [ sorted copyWith: (MCPTranscriptLine text: line contents fullSize: lineSize writtenAt: written + 1) ]
]

{ #category : 'initialization' }
MCPTranscriptDigest >> initialize [

	super initialize.
	limit := 4000.
	semaphore := Semaphore forMutualExclusion.
	lines := self newLines.
	written := forgotten := behind := 0.
	self startLine
]

{ #category : 'testing' }
MCPTranscriptDigest >> isBehind [
	"Whether many strings are left to a write that was interrupted. Another process may keep it from going on for as long as it writes itself."

	^ behind > self capacity
]

{ #category : 'testing' }
MCPTranscriptDigest >> isCut [
	"Whether something written is not shown, not even once."

	^ self settled isSettledCut
]

{ #category : 'private' }
MCPTranscriptDigest >> isSettledCut [

	| held cut |
	held := self heldLines.
	cut := self cutFor: held.
	^ (self hasRoomFor: held cutAt: cut) not or: [ held anySatisfy: [ :each | each fullSize > cut ] ]
]

{ #category : 'accessing' }
MCPTranscriptDigest >> limit [
	"How many characters I show at most."

	^ limit
]

{ #category : 'initialization' }
MCPTranscriptDigest >> limit: anInteger [

	limit := anInteger
]

{ #category : 'private' }
MCPTranscriptDigest >> linesOf: someLines after: theFirstLines [
	"All the others, the last one written first."

	| end |
	end := theFirstLines isEmpty
		       ifTrue: [ 0 ]
		       ifFalse: [ theFirstLines last firstWritten ].
	^ (someLines select: [ :each | each firstWritten > end ]) sorted: [ :one :other | one lastWritten > other lastWritten ]
]

{ #category : 'private' }
MCPTranscriptDigest >> longestCut [
	"How much of one line I hold: all that I can show, beside the note on the rest."

	^ limit - 30
]

{ #category : 'private' }
MCPTranscriptDigest >> newLines [

	^ Dictionary new: self capacity
]

{ #category : 'copying' }
MCPTranscriptDigest >> postCopy [

	| begun |
	super postCopy.
	semaphore := Semaphore forMutualExclusion.
	begun := line contents.
	line := WriteStream on: String new.
	line nextPutAll: begun.
	lines := lines collect: [ :each | each copy ].
	firstLines ifNotNil: [ firstLines := firstLines collect: [ :each | lines at: each text ] ]
]

{ #category : 'accessing' }
MCPTranscriptDigest >> settled [
	"Me with nothing pending. A write that was interrupted, for now or for good, leaves the semaphore locked: then a copy takes what is pending."

	^ semaphore
		  critical: [
				  self addPending.
				  self ]
		  ifLocked: [
				  self copy
					  addPending;
					  yourself ]
]

{ #category : 'private' }
MCPTranscriptDigest >> settledText [

	| held cut |
	held := self heldLines.
	cut := self cutFor: held.
	^ String lf join: ((self hasRoomFor: held cutAt: cut)
			   ifTrue: [ self textsOf: held cutAt: cut ]
			   ifFalse: [ self firstAndLastTextsOf: held ])
]

{ #category : 'private' }
MCPTranscriptDigest >> shortestCut [
	"How much of a long line I show when there are many lines."

	^ limit // 4
]

{ #category : 'private' }
MCPTranscriptDigest >> startLine [
	"No message is sent between the two last assignments, so nobody sees one without the other."

	| empty |
	empty := WriteStream on: String new.
	line := empty.
	lineSize := 0
]

{ #category : 'private' }
MCPTranscriptDigest >> startOf: someLines cutAt: aCut within: aSize [
	"The first of someLines, as many as aSize characters show."

	| room |
	room := aSize.
	someLines withIndexDo: [ :each :index |
			room := room - (each shownTextCutAt: aCut) size - 1.
			room < 0 ifTrue: [ ^ someLines first: index - 1 ] ].
	^ someLines
]

{ #category : 'accessing' }
MCPTranscriptDigest >> text [

	^ self settled settledText
]

{ #category : 'private' }
MCPTranscriptDigest >> textsOf: someLines cutAt: aCut [

	^ someLines collect: [ :each | each shownTextCutAt: aCut ]
]
