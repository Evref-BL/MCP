Extension { #name : 'Context' }

{ #category : '*MCP' }
Context >> mcpFrameName [
	"This frame on one line, by its receiver's class, its method's class when another, and its selector, after [ ] in for a block. Pharo prints a frame so from 14 on; before, a block's frame prints the block's source and that of every block around it, which a failure would repeat for each frame. A message not understood names its selector, as Pharo does. A block in that method has its selector and other temporaries, and the method can be sent with what is no message."

	^ String streamContents: [ :stream |
			  | receiverClass methodClass |
			  self isBlockContext ifTrue: [ stream nextPutAll: '[ ] in ' ].
			  receiverClass := self receiver class.
			  methodClass := self methodClass.
			  stream nextPutAll: receiverClass name.
			  methodClass == receiverClass ifFalse: [
					  stream
						  nextPut: $(;
						  nextPutAll: methodClass name;
						  nextPut: $) ].
			  stream
				  nextPutAll: '>>';
				  nextPutAll: self selector.
			  (self selector = #doesNotUnderstand: and: [ self isBlockContext not and: [ (self tempAt: 1) isKindOf: Message ] ]) ifTrue: [
					  stream
						  space;
						  print: (self tempAt: 1) selector asSymbol ] ]
]
