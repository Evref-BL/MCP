"
Tests how MCPTranscriptDigest keeps what an evaluation writes to the Transcript short enough for an answer.
"
Class {
	#name : 'MCPTranscriptDigestTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Commands',
	#package : 'MCP-Tests',
	#tag : 'Commands'
}

{ #category : 'tests' }
MCPTranscriptDigestTest >> testALongLineTakesTheRoomTheOthersLeave [

	| digest shown |
	digest := MCPTranscriptDigest new.
	digest
		add: 'start' , String lf;
		add: (String new: 9000 withAll: $a) , String lf;
		add: 'end'.
	shown := digest text.
	self assert: (shown size between: digest limit * 3 // 4 and: digest limit).
	self assert: shown lines first equals: 'start'.
	self assert: shown lines second size > 3000.
	self assert: (shown lines second endsWith: ' more characters]').
	self assert: shown lines last equals: 'end'
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testARecorderReplacesADigestLeftBehind [
	"A write interrupted for good would otherwise leave it all that comes after."

	| recorder |
	recorder := MCPTranscriptRecorder limit: 10000.
	(recorder digest instVarNamed: #semaphore) wait.
	10000 timesRepeat: [ recorder record: 'x' , String lf ].
	self deny: recorder digest isBehind.
	self assert: recorder shownContents equals: 'x [10000 times]'
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testAShownTranscriptNeverPassesTheLimit [
	"The line being written counts too."

	{
		[ :index | (index \\ 5000) printString ].
		[ :index | (index \\ 90) printString ].
		[ :index | String new: 980 withAll: ($! asInteger + (index \\ 80)) asCharacter ].
		[ :index | String new: 5000 withAll: ($! asInteger + (index \\ 80)) asCharacter ] } do: [ :lineAt |
			| digest |
			digest := MCPTranscriptDigest new.
			1 to: 5000 do: [ :index | digest add: (lineAt value: index) , String lf ].
			self assert: digest text size <= digest limit.
			digest add: (String new: 5000 withAll: $z).
			self assert: digest text size <= digest limit ]
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testATimeoutBlockWritesOnTopOfTheWriteItInterrupted [
	"The block runs in the same process, before the write it interrupted ends."

	| digest |
	self timeLimit: 30 seconds.
	digest := MCPTranscriptDigest new.
	40 timesRepeat: [
		[ [ digest add: 'flood' , String lf ] repeat ] valueWithin: 5 milliSeconds onTimeout: [ digest add: 'timed out' , String lf ] ].
	digest add: String lf , 'done'.
	self assert: digest text lines last equals: 'done'.
	self assert: (digest text includesSubstring: 'timed out')
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testCountsALineThatComesBackAmongManyOthers [
	"It is shown where it was last written, among the last lines."

	| digest |
	digest := MCPTranscriptDigest new.
	1 to: 5000 do: [ :index |
			digest add: 'Testing item ' , index printString , String lf.
			index \\ 250 = 0 ifTrue: [ digest add: 'FAILED' , String lf ] ].
	digest add: 'done'.
	self assert: (digest text lines last: 3) equals: #( 'Testing item 5000' 'FAILED [20 times]' 'done' )
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testCutsALongLine [

	| digest |
	digest := MCPTranscriptDigest new limit: 40.
	digest
		add: 'abcdefgh';
		add: 'ijklmno'.
	self assert: digest text equals: 'abcdefghij [5 more characters]'.
	self assert: digest isCut.
	digest add: String lf.
	self assert: digest text equals: 'abcdefghij [5 more characters]'.
	self assert: digest isCut
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testEndsALineAtEachKindOfLineEnd [

	| digest |
	digest := MCPTranscriptDigest new.
	digest
		add: 'o';
		add: 'ne' , String cr , 'two' , String crlf , 'thr';
		add: 'ee' , String lf , String lf , 'four'.
	self assert: digest text lines equals: #( 'one' 'two' 'three' 'four' )
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testIsMadeForARecorderAtWorkDuringAnUpgrade [
	"The evaluation that loads this version over an older one writes to a recorder made without a digest."

	| recorder |
	recorder := MCPTranscriptRecorder limit: 10000.
	recorder
		record: 'before' , String lf;
		instVarNamed: #digest put: nil.
	3000 timesRepeat: [ recorder record: 'x' , String lf ].
	recorder record: 'after'.
	self assert: recorder shownContents lines equals: #( 'before' 'x [3000 times]' 'after' )
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testKeepsTheFirstAndTheLastLines [

	| digest |
	digest := MCPTranscriptDigest new limit: 90.
	1 to: 100 do: [ :index | digest add: 'line ' , index printString , String lf ].
	self
		assert: digest text lines
		equals: #( 'line 1' 'line 2' 'line 3' 'line 4' '[93 lines left out]' 'line 98' 'line 99' 'line 100' ).
	self assert: digest isCut
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testKeepsTheLinesLeftToABackgroundWriter [
	"The background process is interrupted in the middle of a write, and the lines written meanwhile are left to it. Only the interrupted line may run into the next one."

	| recorder writer shown |
	recorder := MCPTranscriptRecorder limit: 10000.
	10 timesRepeat: [
			writer := [ [ recorder record: 'background' , String lf ] repeat ] forkAt: Processor activePriority - 1.
			3 milliSeconds wait.
			5000 timesRepeat: [ recorder record: 'line' , String lf ].
			1 milliSecond wait.
			writer terminate.
			recorder record: String lf ].
	shown := recorder shownContents lines detect: [ :each | each beginsWith: 'line [' ].
	self assert: ((shown allButFirst: 'line [' size) asInteger between: 49900 and: 50000)
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testShowsARepeatedLineOnceWithItsCount [
	"A Famix load wrote two lines in turn, which hid all that came after them."

	| digest |
	digest := MCPTranscriptDigest new.
	78 timesRepeat: [ digest add: 'Unknown property' , String lf , 'Setter detected' , String lf ].
	digest add: 'done'.
	self assert: digest text lines equals: #( 'Unknown property [78 times]' 'Setter detected [78 times]' 'done' ).
	self deny: digest isCut
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testShowsWhatCameAfterAWriteInterruptedForGood [
	"Such a write may leave the semaphore locked, however careful it is. Reading leaves the digest as it is."

	| digest |
	digest := MCPTranscriptDigest new limit: 90.
	50 timesRepeat: [ 1 to: 100 do: [ :index | digest add: 'line ' , index printString , String lf ] ].
	(digest instVarNamed: #semaphore) wait.
	digest
		add: 'line 1' , String lf;
		add: 'end'.
	2 timesRepeat: [
			self assert: digest text lines equals: #( 'line 1 [51 times]' '[4947 lines left out]' 'line 98' 'line 99' 'line 100' 'end' ).
			self assert: digest isCut ]
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testTakesLinesAfterAWriterWasTerminated [
	"The code may stop a process of its own that writes, wherever that process is, and go on writing."

	| digest |
	digest := MCPTranscriptDigest new.
	20 timesRepeat: [
			| index writer |
			index := 0.
			writer := [
				          [
					          index := index + 1.
					          digest add: index printString , String lf ] repeat ] forkAt: Processor userBackgroundPriority.
			5 milliSeconds wait.
			writer terminate.
			self assert: digest text size <= digest limit ].
	digest add: String lf.
	1 to: 5000 do: [ :index | digest add: 'line ' , index printString , String lf ].
	self assert: digest text lines last equals: 'line 5000'
]

{ #category : 'tests' }
MCPTranscriptDigestTest >> testTheFirstLinesAreThoseWrittenFirst [
	"Their counts grow after others were left out, so that fewer of them have room."

	| digest |
	digest := MCPTranscriptDigest new limit: 90.
	50 timesRepeat: [ 1 to: 100 do: [ :index | digest add: 'line ' , index printString , String lf ] ].
	self assert: digest text lines equals: #( 'line 1 [50 times]' '[4947 lines left out]' 'line 98' 'line 99' 'line 100' )
]
