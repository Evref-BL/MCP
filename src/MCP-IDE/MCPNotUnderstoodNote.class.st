"
Says what a message its receiver did not understand was most likely meant to be, when its receiver or its keywords tell: a message the other side of the receiver's class understands, as a constructor compiled on the instance side and sent to the class, or two messages run together, as sorted:collect: for sorted: then collect:. For a message sent to nil, which nil's own selectors say nothing about, it names instead the send in the caller's own code it came from, past the methods that came with the image, which only noticed the nil, and the variable that held nil.

A method that came with the image has its source in the image's .sources file: it is Pharo's own, or that of a project Pharo bundles, never the caller's code and never one to compile again on the other side. A method compiled since has its source in the .changes file, whether it is the caller's or a library's loaded with it, which the image cannot tell apart: only one that cannot run on its side, as an instance-side method sending new to itself, is offered to be compiled on the other.

It reads the frames that sent the message, so it is made while the stack that raised the error is still there.
"
Class {
	#name : 'MCPNotUnderstoodNote',
	#superclass : 'Object',
	#instVars : [
		'receiver',
		'selector',
		'sender'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'private' }
MCPNotUnderstoodNote class >> callerTextOf: aContext [
	"The code, for code evaluated as a DoIt; otherwise the method aContext runs, or the one that defines the block it runs, as its frame prints it: the receiver's class, the method's class in parentheses when it differs, and the selector, as in ZooLion(ZooAnimal)>>feed:. A block that refers to no variable of its method runs with nil as its receiver, which says nothing of the method's own, so the method's class stands alone then."

	| method receiverClass |
	method := aContext compiledCode method.
	method selector isDoIt ifTrue: [ ^ 'The code' ].
	receiverClass := aContext receiver class.
	^ String streamContents: [ :stream |
			  (receiverClass == method methodClass or: [ (receiverClass inheritsFrom: method methodClass) not ])
				  ifTrue: [ stream nextPutAll: method methodClass name ]
				  ifFalse: [
						  stream
							  nextPutAll: receiverClass name;
							  nextPut: $(;
							  nextPutAll: method methodClass name;
							  nextPut: $) ].
			  stream
				  nextPutAll: '>>';
				  nextPutAll: method selector ]
]

{ #category : 'accessing' }
MCPNotUnderstoodNote class >> chainedSend: aSelector splitAt: anIndex [
	"As in: sorted:collect: is one message. To send collect: to what sorted: answers, put the sorted: send in parentheses: (... sorted: ...) collect: ..."

	| first firstSelector rest |
	first := aSelector keywords first: anIndex.
	rest := aSelector keywords allButFirst: anIndex.
	firstSelector := '' join: first.
	^ String streamContents: [ :stream |
			  stream << aSelector << ' is one message. To send ' << ('' join: rest) << ' to what ' << firstSelector << ' answers, put the '
			  << firstSelector << ' send in parentheses: (...'.
			  first do: [ :each | stream << ' ' << each << ' ...' ].
			  stream nextPut: $).
			  rest do: [ :each | stream << ' ' << each << ' ...' ] ]
]

{ #category : 'accessing' }
MCPNotUnderstoodNote class >> chainedSendTextFor: aSelector whereFirstPart: aBlock [
	"Keywords that run two messages together, as sorted:collect: for sorted: then collect:, split at the first place where aBlock accepts the keywords before it and a method somewhere in the image implements the rest: Smalltalk reads the keywords of one send as one selector. nil when no split does."

	| keywords |
	keywords := aSelector keywords.
	^ (1 to: keywords size - 1)
		  detect: [ :split |
			  (aBlock value: ('' join: (keywords first: split))) and: [
				  self isImplementedSelector: ('' join: (keywords allButFirst: split)) ] ]
		  ifFound: [ :split | self chainedSend: aSelector splitAt: split ]
		  ifNone: [ nil ]
]

{ #category : 'private' }
MCPNotUnderstoodNote class >> instanceCreationsSentToSelfBy: aMethod of: aClass [
	"The sends of new, new:, basicNew or basicNew: that aMethod, an instance-side method of aClass, makes to itself and that instances of aClass do not understand. An instance-side method that makes one is a constructor compiled on the wrong side: it cannot run on an instance, only on the class. None for a method that came with the image, which is never one to compile again on the other side."

	(self isCompiledSinceTheImageShipped: aMethod) ifFalse: [ ^ #(  ) ].
	^ aMethod ast sendNodes select: [ :node |
			  node receiver isSelfOrSuperVariable and: [
				  (#( #new #new: #basicNew #basicNew: ) includes: node selector) and: [ (aClass canUnderstand: node selector) not ] ] ]
]

{ #category : 'accessing' }
MCPNotUnderstoodNote class >> instanceSideAdviceFor: aMethod of: aClass [
	"What to do with a send to aClass of aMethod, one of its instance-side methods, whether it was sent, as evaluate and test_run say, or is about to be, as method_compile's critique says: both take it from here, so they cannot give opposite advice. A constructor compiled on the instance side, which sends new to itself, cannot run on an instance either: it is compiled on the class side instead. Any other method is sent to an instance, even one compiled since the image shipped, which may be a library's, as a setter is when new was forgotten. The class of Smalltalk globals has an instance everyone means, which a new one, empty, is not."

	^ String streamContents: [ :stream |
			  (self instanceCreationsSentToSelfBy: aMethod of: aClass)
				  ifEmpty: [
						  stream nextPutAll: 'Send it to an instance'.
						  self class environment class == aClass ifTrue: [ stream nextPutAll: ', such as Smalltalk globals' ] ]
				  ifNotEmpty: [ :creations |
						  stream << 'It sends ' << creations first selector << ' to self, which instances of ' << aClass name
						  << ' do not understand: compile it with method_compile and side class to send it to ' << aClass name ].
			  stream nextPut: $. ]
]

{ #category : 'testing' }
MCPNotUnderstoodNote class >> isCompiledSinceTheImageShipped: aCompiledMethod [
	"Whether aCompiledMethod was compiled into the image after it shipped, as the caller's own methods are: its source is in the image's .changes file."

	^ (self sourceFileIndexOf: aCompiledMethod) = 2
]

{ #category : 'testing' }
MCPNotUnderstoodNote class >> isImplementedSelector: aString [
	"Whether a method somewhere in the image has aString as its selector. A string no symbol was ever made of is no method's selector."

	| selector |
	selector := Symbol findInterned: aString.
	^ selector isNotNil and: [ (SystemNavigation default allImplementorsOf: selector) isNotEmpty ]
]

{ #category : 'testing' }
MCPNotUnderstoodNote class >> isShippedWithTheImage: aCompiledMethod [
	"Whether aCompiledMethod came with the image, as the methods of Pharo and of every project it bundles do: their source is in the image's .sources file."

	^ (self sourceFileIndexOf: aCompiledMethod) = 1
]

{ #category : 'instance creation' }
MCPNotUnderstoodNote class >> on: aMessageNotUnderstood [
	"Made while the stack that raised aMessageNotUnderstood is still there, which holds the frame that sent the message."

	^ self new
		  initializeReceiver: aMessageNotUnderstood receiver
		  selector: aMessageNotUnderstood message selector
		  sender: (self senderOf: aMessageNotUnderstood)
]

{ #category : 'private' }
MCPNotUnderstoodNote class >> runsCodeShippedWithTheImage: aContext [
	"Whether the method aContext runs, or the one that defines the block it runs, came with the image. Code evaluated as a DoIt never did: it was compiled when it ran, and has no source pointer."

	^ self isShippedWithTheImage: aContext compiledCode method
]

{ #category : 'private' }
MCPNotUnderstoodNote class >> senderOf: aMessageNotUnderstood [
	"The frame that sent the message: the sender of the doesNotUnderstand: the virtual machine sent in its place, which Pharo 14 signals from a frame above it and earlier versions from that frame itself. An override of doesNotUnderstand: that passes the message on to super, as nil's own does in Pharo 10 and 11, runs another inside it, so the one the virtual machine sent is the outermost of those its receiver runs one inside the other. nil when the error was raised some other way."

	| isNotUnderstood |
	isNotUnderstood := [ :context |
	                   context isNotNil and: [
		                   context selector == #doesNotUnderstand: and: [ context receiver == aMessageNotUnderstood receiver ] ] ].
	^ ((aMessageNotUnderstood signalerContext ifNil: [ ^ nil ]) findContextSuchThat: isNotUnderstood) ifNotNil: [ :innermost |
			  | outermost |
			  outermost := innermost.
			  [ isNotUnderstood value: outermost sender ] whileTrue: [ outermost := outermost sender ].
			  outermost sender ]
]

{ #category : 'private' }
MCPNotUnderstoodNote class >> sourceFileIndexOf: aCompiledMethod [
	"Which file holds aCompiledMethod's source: 1 for the image's .sources file, where the methods the image came with have theirs, 2 for its .changes file, where every method compiled since has its own, and 0 when that cannot be told, as for a method with no source pointer. Pharo 14 keeps its current sources manager in FilesSourcesManager's hierarchy, where one of another kind, as NoSourcesManager in an image deployed without its source files, has no file to tell; earlier versions keep theirs in SourceFiles."

	| sources |
	aCompiledMethod hasSourcePointer ifFalse: [ ^ 0 ].
	sources := self environment
		           at: #FilesSourcesManager
		           ifPresent: [ :filesSourcesManager |
				           (filesSourcesManager current isKindOf: filesSourcesManager) ifFalse: [ ^ 0 ].
				           filesSourcesManager current ]
		           ifAbsent: [ self environment at: #SourceFiles ].
	^ sources fileIndexFromSourcePointer: aCompiledMethod sourcePointer
]

{ #category : 'private' }
MCPNotUnderstoodNote >> chainedSendText [
	"Keywords whose first part the receiver understands, and whose rest something implements, were most likely meant as two sends."

	^ self class chainedSendTextFor: selector whereFirstPart: [ :firstPart | self receiverUnderstands: firstPart ]
]

{ #category : 'private' }
MCPNotUnderstoodNote >> classSideText [
	"For an instance sent a message only its class understands, as a constructor sent to a new instance. Nothing in a class-side method tells that it was meant for the instances: one that sends itself a message only they understand may as well be left for a subclass's class side to answer, so it is sent to the class, never moved."

	^ String streamContents: [ :stream |
			  stream << receiver class name << ' itself understands ' << selector << ', but its instances do not: ' << selector
			  << ' is a class-side method. Send it to ' << receiver class name << '.' ]
]

{ #category : 'private' }
MCPNotUnderstoodNote >> indexOfNilIn: aContext [
	"Which of the receiver and the arguments aContext was sent is nil: 0 for the receiver, the index of the first argument that is, or nil when none is."

	aContext receiver ifNil: [ ^ 0 ].
	^ (1 to: aContext numArgs) detect: [ :index | (aContext tempAt: index) isNil ] ifNone: [ nil ]
]

{ #category : 'initialization' }
MCPNotUnderstoodNote >> initializeReceiver: anObject selector: aSelector sender: aContextOrNil [

	receiver := anObject.
	selector := aSelector.
	sender := aContextOrNil
]

{ #category : 'private' }
MCPNotUnderstoodNote >> instanceSideTextFor: aMethod [
	"For a class sent a message only its instances understand, through aMethod: that its instances understand it, and what to do, as instanceSideAdviceFor:of: says."

	^ String streamContents: [ :stream |
			  stream << 'Instances of ' << receiver name << ' understand ' << selector << ', but ' << receiver name << ' itself does not: '
			  << selector << ' is an instance-side method. ' << (self class instanceSideAdviceFor: aMethod of: receiver) ]
]

{ #category : 'testing' }
MCPNotUnderstoodNote >> leavesOutSuggestions [
	"Whether the selectors that resemble the message are beside the point: nil's own say nothing of what was meant to be sent to it, a message the other side of the class understands was not mistyped, and those that resemble onUpgradeUseIncoming keep the loaded version. Two messages run together are only a guess, which a mistyped selector can match too, so the selectors stay beside that note."

	^ receiver isNil or: [ self otherSideText isNotNil or: [ self metacelloUpgradeText isNotNil ] ]
]

{ #category : 'accessing' }
MCPNotUnderstoodNote >> meantText [
	"What the message was most likely meant to be, or nil when neither its receiver nor its keywords tell. That the other side of the class understands the whole selector is a fact, and comes before reading the keywords as two messages, a guess that every selector starting with one a class understands, such as at:, would match. A message sent to nil has none: nil understands nothing anyone means to send it. Nor has one whose selector is no symbol, as perform: nil raises before Pharo 14: it has no keywords to read."

	(receiver isNil or: [ selector isSymbol not ]) ifTrue: [ ^ nil ].
	^ self otherSideText ifNil: [ self metacelloUpgradeText ifNil: [ self chainedSendText ] ]
]

{ #category : 'private' }
MCPNotUnderstoodNote >> messageNodeRunBy: aContext [
	"The send aContext was making, as its source reads, or nil when its source cannot be read as one."

	| node |
	node := [ aContext sourceNodeExecuted ]
		        on: Error
		        do: [ :error | nil ].
	(node isNotNil and: [ node isMessage ]) ifFalse: [ ^ nil ].
	^ node
]

{ #category : 'private' }
MCPNotUnderstoodNote >> metacelloUpgradeText [
	"Metacello has onConflictUseIncoming and onDowngradeUseIncoming, and no such message for an upgrade, which it takes anyway."

	((receiver isKindOf: Metacello) and: [ #( #onUpgradeUseIncoming #onUpgradeUseIncoming: ) includes: selector ]) ifFalse: [ ^ nil ].
	^ String streamContents: [ :stream |
			  stream << 'Metacello loads an upgrade unless told otherwise, so leave ' << selector
			  <<
			  ' out. The same project from another repository is a conflict: to load it, send onConflictUseIncoming; ignoreImage; get before load.' ]
]

{ #category : 'accessing' }
MCPNotUnderstoodNote >> nilReceiverText [
	"For a message sent to nil: the send in the caller's own code it came from, in the code evaluated as a DoIt or the first method that did not come with the image, and which of that send's receiver and arguments was nil, named by the variable it was read from, as in: The code sent > with the argument width, which is nil. Comparing a number with nil, or adding nil to it, fails in Pharo's own methods, which send nil a message of their own on the number's behalf, and may pass through others the code never sent, as adding a number to a point does. nil when no frame of the caller's own code is known."

	| callee caller |
	caller := sender ifNil: [ ^ nil ].
	[ self class runsCodeShippedWithTheImage: caller ] whileTrue: [
			callee := caller.
			caller := caller sender ifNil: [ ^ nil ] ].
	callee ifNil: [ ^ self nilSendTextFrom: caller sent: selector nilAt: 0 ].
	callee isBlockContext ifTrue: [ ^ nil ].
	^ self nilSendTextFrom: caller sent: callee selector nilAt: (self indexOfNilIn: callee)
]

{ #category : 'private' }
MCPNotUnderstoodNote >> nilSendTextFrom: aContext sent: aSelector nilAt: anIndexOrNil [
	"The send of aSelector that aContext was making, and which of its operands was nil: 0 for its receiver, a positive index for that argument, nil for neither. The send is named as the code wrote it: a send the code did not write, as the <= that an inlined to:do: or timesRepeat: makes or the message perform: sends, says only that the code's send met the nil, and a send whose source cannot be read leaves the frame alone."

	| node |
	node := self messageNodeRunBy: aContext.
	^ String streamContents: [ :stream |
			  stream nextPutAll: (self class callerTextOf: aContext).
			  node ifNil: [ stream nextPutAll: ' sent a message that met the nil' ] ifNotNil: [
					  stream
						  nextPutAll: ' sent ';
						  nextPutAll: node selector.
					  node selector == aSelector
						  ifTrue: [ self printOperandAt: anIndexOrNil of: node on: stream ]
						  ifFalse: [ stream nextPutAll: ', which met the nil' ] ].
			  stream nextPut: $. ]
]

{ #category : 'private' }
MCPNotUnderstoodNote >> otherSideText [
	"A class that does not understand a message its instances understand, or an instance one its class side defines. Behavior, ClassDescription and Class give every class side their methods, which no instance was meant to understand, so only a class side of the receiver's own hierarchy counts."

	receiver class isMeta ifTrue: [ ^ (receiver lookupSelector: selector) ifNotNil: [ :method | self instanceSideTextFor: method ] ].
	^ (receiver class classSide lookupSelector: selector) ifNotNil: [ :method |
		  method methodClass isMeta ifTrue: [ self classSideText ] ]
]

{ #category : 'private' }
MCPNotUnderstoodNote >> printOperandAt: anIndexOrNil of: aMessageNode on: aStream [
	"Which of aMessageNode's receiver, at 0, and arguments was nil, named by the variable it was read from, as in: with the argument width, which is nil. nil for anIndexOrNil says none was, and the nil was met further in."

	| operand |
	anIndexOrNil ifNil: [ ^ aStream nextPutAll: ', whose receiver and arguments are not nil: the nil was met inside it' ].
	aStream nextPutAll: (anIndexOrNil = 0
			 ifTrue: [ ' to ' ]
			 ifFalse: [ ' with the argument ' ]).
	operand := anIndexOrNil = 0
		           ifTrue: [ aMessageNode receiver ]
		           ifFalse: [ aMessageNode arguments at: anIndexOrNil ].
	operand isVariable ifFalse: [ ^ aStream nextPutAll: 'nil' ].
	aStream
		nextPutAll: operand name;
		nextPutAll: ', which is nil'
]

{ #category : 'private' }
MCPNotUnderstoodNote >> receiverUnderstands: aString [
	"A string no symbol was ever made of is no selector the receiver understands."

	| symbol |
	symbol := Symbol findInterned: aString.
	^ symbol isNotNil and: [ receiver class canUnderstand: symbol ]
]

{ #category : 'accessing' }
MCPNotUnderstoodNote >> text [
	"What a failure says beside its message: for a message sent to nil, the send in the caller's own code it came from, and otherwise what the message was most likely meant to be. nil when neither can be told."

	receiver ifNil: [ ^ self nilReceiverText ].
	^ self meantText
]
