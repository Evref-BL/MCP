"
Tests that what leaves the image can always be encoded in UTF-8, whatever characters its text holds, and that the reader sees which characters were not Unicode's.
"
Class {
	#name : 'MCPJSONWriterTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Transport',
	#package : 'MCP-Tests',
	#tag : 'Transport'
}

{ #category : 'private' }
MCPJSONWriterTest >> call: aToolName arguments: someArgumentsInJSON [
	"The text a client reads after the call, through the bytes it receives."

	| answer |
	answer := self handleJSON: (String streamContents: [ :stream |
				           stream << '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"' << aToolName << '","arguments":'
				           << someArgumentsInJSON << '}}' ]).
	^ (((STONJSON fromString: answer utf8Encoded utf8Decoded) at: 'result') at: 'content') first at: 'text'
]

{ #category : 'private - classes' }
MCPJSONWriterTest >> fixtureClassNames [

	^ #( 'MCPJSONWriterTestTarget' )
]

{ #category : 'private' }
MCPJSONWriterTest >> stringOf: someCodes [

	^ String withAll: (someCodes collect: [ :each | Character value: each ])
]

{ #category : 'tests' }
MCPJSONWriterTest >> testACharacterThatIsNotUnicodesIsShownByItsCode [

	{
		(16rD800 -> 'aé<U+D800>').
		(16rDFFF -> 'aé<U+DFFF>').
		(16r110000 -> 'aé<U+110000>') } do: [ :each |
			self
				assert: (MCPJSONWriter encodable: (self stringOf: {
								  $a asInteger.
								  $é asInteger.
								  each key }))
				equals: each value ]
]

{ #category : 'tests' }
MCPJSONWriterTest >> testADictionaryKeyIsShownLikeAnyText [

	self assert: (MCPJSONWriter textOf: { ((self stringOf: #( 16rD800 )) -> 1) } asDictionary) equals: '{"<U+D800>":1}'
]

{ #category : 'tests' }
MCPJSONWriterTest >> testALogLineHoldingSuchACharacterCanBeWritten [

	self assert: (MCPLocalObservabilityBackend new jsonStringFor: { (self stringOf: #( 16rD800 )) }) equals: '["<U+D800>"]'
]

{ #category : 'tests' }
MCPJSONWriterTest >> testANotificationHoldingSuchACharacterCanBeSent [

	| notification |
	notification := MCPEventStream new
		                notificationFor: 'notifications/message'
		                parameters: { ('data' -> (self stringOf: #( 16rD800 ))) } asDictionary.
	self
		assert: ((STONJSON fromString: notification utf8Encoded utf8Decoded) at: 'params')
		equals: { ('data' -> '<U+D800>') } asDictionary
]

{ #category : 'tests' }
MCPJSONWriterTest >> testASurrogatePairIsShownAsItsTwoHalves [
	"Two characters of the string, so two are shown: Pharo keeps the character such a pair stands for as one."

	self assert: (MCPJSONWriter encodable: (self stringOf: #( 16rD83D 16rDE00 ))) equals: '<U+D83D><U+DE00>'
]

{ #category : 'tests' }
MCPJSONWriterTest >> testATestFailingOnSuchACharacterLeavesTheOtherResults [

	| answer target |
	target := self
		          createClassNamed: 'MCPJSONWriterTestTarget'
		          superclassName: 'TestCase'
		          slots: #(  )
		          classSlots: #(  ).
	self
		ensureMethodSource: 'testFails
	self assert: (String with: (Character value: 16rD800)) equals: ''a'''
		protocol: 'tests'
		on: target.
	self
		ensureMethodSource: 'testPasses
	self assert: 3 + 4 equals: 7'
		protocol: 'tests'
		on: target.
	answer := self call: 'test_run' arguments: '{"classes":["MCPJSONWriterTestTarget"]}'.
	self assert: (answer includesSubstring: 'Ran 2 tests (1 passed)').
	self assert: (answer includesSubstring: 'Got ''<U+D800>'' instead of ''a''')
]

{ #category : 'tests' }
MCPJSONWriterTest >> testAValueHoldingSuchACharacterIsAnswered [

	self assert: (self call: 'evaluate' arguments: '{"code":"String with: (Character value: 16rD800)"}') equals: '''<U+D800>'''.
	self assert: (self call: 'evaluate' arguments: '{"code":"String with: (Character value: 16r110000)"}') equals: '''<U+110000>'''
]

{ #category : 'tests' }
MCPJSONWriterTest >> testAnArgumentHoldingSuchACharacterIsReceived [
	"JSON can write one half of a surrogate pair alone, and the call then runs like any other."

	self assert: (self call: 'class_get' arguments: '{"name":"\ude00"}') equals: 'Class <U+DE00> does not exist.'
]

{ #category : 'tests' }
MCPJSONWriterTest >> testAnErrorHoldingSuchACharacterIsAnswered [

	self
		assert:
		(self call: 'evaluate' arguments: '{"code":"self error: ''bad '' , (String with: (Character value: 16rD800))"}') lines first
		equals: 'Evaluation failed during execution (Error): bad <U+D800>'
]

{ #category : 'tests' }
MCPJSONWriterTest >> testTextThatCanBeEncodedIsLeftAsItIs [
	"The encoder refuses none of these, so they stay the characters they are."

	#( 0 97 255 16rD7FF 16rE000 16rFEFF 16r1F600 16r10FFFF ) do: [ :each |
			| text |
			text := self stringOf: {
					        $a asInteger.
					        each }.
			self assert: (MCPJSONWriter encodable: text) identicalTo: text.
			text utf8Encoded ]
]

{ #category : 'tests' }
MCPJSONWriterTest >> testTheLastCharacterOfThreeBytesArrivesAsItself [
	"U+FFFF, which is written as JSON's escape."

	| text |
	text := self stringOf: #( 97 16rFFFF 98 ).
	self assert: (STONJSON fromString: (MCPJSONWriter textOf: { text })) equals: { text }.
	self
		assert: (self call: 'evaluate' arguments: '{"code":"self error: (String with: (Character value: 16rFFFF))"}') lines first
		equals: 'Evaluation failed during execution (Error): ' , (self stringOf: #( 16rFFFF ))
]

{ #category : 'tests' }
MCPJSONWriterTest >> testTheLengthAnnouncedIsTheLengthSent [
	"A client waits for every byte announced. The characters are those at both ends of each length UTF-8 has, and around those it cannot carry."

	#( 0 16r7F 16r80 16rFF 16r7FF 16r800 16rD7FF 16rD800 16rDFFF 16rE000 16rFFFE 16rFFFF 16r10000 16r10FFFF 16r110000 ) do: [ :each |
			| text |
			text := MCPJSONWriter textOf: { (self stringOf: { each }) }.
			self assert: (ZnEntity json: text) contentLength equals: text utf8Encoded size ]
]

{ #category : 'tests' }
MCPJSONWriterTest >> testTheTranscriptHoldingSuchACharacterIsAnswered [

	self assert:
		((self call: 'evaluate' arguments: '{"code":"Transcript show: (String with: (Character value: 16rDFFF)). 3"}')
			 includesSubstring: '<U+DFFF>')
]
