"
Tests the server-to-client notification stream.

Every wait here is bounded, so a stream that never delivers fails the test instead of hanging the run.
"
Class {
	#name : 'MCPEventStreamTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Transport',
	#package : 'MCP-Tests',
	#tag : 'Transport'
}

{ #category : 'tests' }
MCPEventStreamTest >> testAGetAcceptingEventStreamOpensAStream [

	| server request response |
	server := MCPHTTPServer new.
	request := ZnRequest get: '/'.
	request headers at: 'Accept' put: 'text/event-stream'.
	response := server answerGet: request with: ZnResponse new.
	self assert: response entity class equals: MCPEventStreamEntity.
	self assert: server eventStreams size equals: 1.
	self assert: server eventStreams first isOpen.
	server closeEventStreams
]

{ #category : 'tests' }
MCPEventStreamTest >> testAGetWithoutEventStreamAcceptIsStillRefused [

	| server response |
	server := MCPHTTPServer new.
	response := server answerGet: (ZnRequest get: '/') with: ZnResponse new.
	self assertEmpty: server eventStreams.
	self deny: response entity class equals: MCPEventStreamEntity
]

{ #category : 'tests' }
MCPEventStreamTest >> testASilentStreamKeepsItsConnectionAlive [
	"The keep-alive is an SSE comment, and the stream goes on writing after it."

	| frame text |
	frame := String with: $: with: Character lf.
	text := self text: MCPEventStreamKeepingAliveAtOnce new whileDoing: [ ] untilItIncludes: frame , frame.
	self assertEmpty: (text copyReplaceAll: frame with: '')
]

{ #category : 'tests' }
MCPEventStreamTest >> testAStreamIsSentInChunksWithoutALength [
	"A stream that stays open has no length to declare, and a strict client refuses a Content-Length that is no number. It goes in chunks, which end it cleanly."

	| server request response text |
	server := MCPHTTPServer new.
	request := ZnRequest get: '/'.
	request headers at: 'Accept' put: 'text/event-stream'.
	response := server answerGet: request with: ZnResponse new.
	server closeEventStreams.
	text := (ByteArray streamContents: [ :out | response writeOn: out ]) utf8Decoded.
	self deny: (text includesSubstring: 'Content-Length').
	self assert: (text includesSubstring: 'Transfer-Encoding: chunked').
	self assert: (text endsWith: (String crlf join: #( '' '' '0' '' '' )))
]

{ #category : 'tests' }
MCPEventStreamTest >> testAddingAPromptToACuratedCatalogTellsListeningClients [

	| mcp stream |
	mcp := self mcpWithoutObservabilityExport.
	mcp onlyPrompts: #(  ).
	stream := MCPEventStream new.
	mcp server addEventStream: stream.
	self text: stream whileDoing: [ mcp addPrompt: MCPGreetingTestPrompt ] untilItIncludes: 'notifications/prompts/list_changed'
]

{ #category : 'tests' }
MCPEventStreamTest >> testAddingAToolTellsListeningClients [

	| mcp stream text |
	mcp := self mcpWithoutObservabilityExport.
	stream := MCPEventStream new.
	mcp server addEventStream: stream.
	text := self
		        text: stream
		        whileDoing: [ mcp addTool: MCPHaltingTestTool ]
		        untilItIncludes: 'notifications/tools/list_changed'.
	self assert: (text beginsWith: 'data: ')
]

{ #category : 'tests' }
MCPEventStreamTest >> testBroadcastDropsListenersWhoseClientHasGone [

	| server open closed |
	server := MCPHTTPServer new.
	open := MCPEventStream new.
	closed := MCPEventStream new.
	server
		addEventStream: open;
		addEventStream: closed.
	closed close.
	server broadcastNotification: 'notifications/tools/list_changed' parameters: nil.
	self assert: server eventStreams asArray equals: { open }.
	server closeEventStreams
]

{ #category : 'tests' }
MCPEventStreamTest >> testClosedStreamTakesNoMoreEvents [

	| stream |
	stream := MCPEventStream new.
	stream close.
	stream write: 'ignored'.
	self deny: stream isOpen
]

{ #category : 'tests' }
MCPEventStreamTest >> testEachEventIsOneSseFrameEndedByABlankLine [

	| stream text |
	stream := MCPEventStream new.
	text := self
		        text: stream
		        whileDoing: [
				        stream write: '{"a":1}'.
				        stream write: '{"b":2}' ]
		        untilItIncludes: 'data: {"b":2}'.
	self assert: (text includesSubstring: (String streamContents: [ :stream | stream << 'data: {"a":1}' << String lf << String lf ]))
]

{ #category : 'private' }
MCPEventStreamTest >> text: anEventStream whileDoing: aBlock untilItIncludes: aSubstring [
	"Drive the stream's writer onto a binary stream of our own, so frames can be read back without a socket, and wait only as long as a working stream would need."

	| target writer deadline text |
	target := WriteStream on: (ByteArray new: 0).
	writer := [ anEventStream writeOn: target ] forkAt: Processor userBackgroundPriority.
	[
		aBlock value.
		deadline := DateAndTime now + 5 seconds.
		text := ''.
		[ text includesSubstring: aSubstring ] whileFalse: [
				DateAndTime now > deadline ifTrue: [ self fail: 'timed out waiting for ' , aSubstring printString ].
				(Delay forMilliseconds: 10) wait.
				text := target contents utf8Decoded ] ] ensure: [
			anEventStream close.
			writer terminate ].
	^ text
]
