"
I am a line of a MCPTranscriptDigest: my text, or its beginning when it is very long, how many times it was written, and where it came first and last among all the lines written.
"
Class {
	#name : 'MCPTranscriptLine',
	#superclass : 'Object',
	#instVars : [
		'text',
		'count',
		'firstWritten',
		'lastWritten',
		'fullSize'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPTranscriptLine class >> text: aString fullSize: aSize writtenAt: anInteger [

	^ self new
		  text: aString fullSize: aSize;
		  writtenAt: anInteger;
		  yourself
]

{ #category : 'instance creation' }
MCPTranscriptLine class >> text: aString writtenAt: anInteger [

	^ self text: aString fullSize: aString size writtenAt: anInteger
]

{ #category : 'accessing' }
MCPTranscriptLine >> count [

	^ count
]

{ #category : 'accessing' }
MCPTranscriptLine >> firstWritten [

	^ firstWritten
]

{ #category : 'accessing' }
MCPTranscriptLine >> fullSize [
	"How many characters were written, of which text may hold only the first ones."

	^ fullSize
]

{ #category : 'initialization' }
MCPTranscriptLine >> initialize [

	super initialize.
	count := 0
]

{ #category : 'accessing' }
MCPTranscriptLine >> lastWritten [

	^ lastWritten
]

{ #category : 'accessing' }
MCPTranscriptLine >> shownTextCutAt: aSize [
	"My text, with how much of it is cut after aSize characters, and how many times it was written when that was more than once."

	| shown |
	shown := fullSize > aSize
		         ifTrue: [
				         '{1} [{2} more characters]' format: {
						         (text first: aSize).
						         (fullSize - aSize) } ]
		         ifFalse: [ text ].
	^ count = 1
		  ifTrue: [ shown ]
		  ifFalse: [
				  '{1} [{2} times]' format: {
						  shown.
						  count } ]
]

{ #category : 'accessing' }
MCPTranscriptLine >> shownTextInARow [
	"My text as it was written, count times in a row, or once with its count where that is shorter. One empty line separates others as well as several do."

	| folded |
	text ifEmpty: [ ^ text ].
	folded := '{1} [{2} times in a row]' format: {
			          text.
			          count }.
	^ folded size < (count * (text size + 1))
		  ifTrue: [ folded ]
		  ifFalse: [ String lf join: (Array new: count withAll: text) ]
]

{ #category : 'accessing' }
MCPTranscriptLine >> text [

	^ text
]

{ #category : 'initialization' }
MCPTranscriptLine >> text: aString fullSize: anInteger [

	text := aString.
	fullSize := anInteger
]

{ #category : 'updating' }
MCPTranscriptLine >> writtenAt: anInteger [

	count := count + 1.
	firstWritten ifNil: [ firstWritten := anInteger ].
	lastWritten := anInteger
]
