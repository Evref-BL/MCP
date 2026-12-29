"
Compiles each source a call gives into one class, creating a method whose selector the class lacks and replacing one it has.
"
Class {
	#name : 'MCPToolCompileMethod',
	#superclass : 'MCPToolMethodMutation',
	#category : 'MCP-IDE-Tools',
	#package : 'MCP-IDE',
	#tag : 'Tools'
}

{ #category : 'metadata' }
MCPToolCompileMethod class >> toolName [

	^ 'method_compile'
]

{ #category : 'private - results' }
MCPToolCompileMethod >> addCritiquesOf: aCompiledMethod to: data [
	"What its critiques find in the method as the call leaves the class. A batch adds them once every source has compiled, and reads data only then: critiqued as it compiled, a method that sends what a later source defines would read as sending what nothing implements."

	| critiques |
	critiques := self critiqueDataForMethod: aCompiledMethod.
	critiques ifNotEmpty: [ data at: #critiques put: critiques ]
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> anotherMethodIn: aSource upToLine: aLineNumber do: aBlock [
	"aBlock gets the selector line and the number of the earliest line that starts another method, past the first line and no further than aLineNumber, the line the compile failed on: what comes before it is a whole method. The compiler fails on that line, reading its selector as a name it does not know or as a keyword without a receiver, or further on, reading the second body as the rest of the first method's last statement until a return, temporaries or a comment no longer continue it."

	| lineNumber source |
	source := aSource asString.
	lineNumber := 0.
	source lineIndicesDo: [ :start :end :endWithLineEnding |
			lineNumber := lineNumber + 1.
			lineNumber > aLineNumber ifTrue: [ ^ self ].
			lineNumber > 1 ifTrue: [
					(self selectorLineStartingAMethodIn: (source copyFrom: start to: end)) ifNotNil: [ :selectorLineNode |
						(self methodNodeOf: (source first: start - 1)) ifNotNil: [ :methodNode | ^ aBlock value: selectorLineNode value: lineNumber ] ] ] ]
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> argumentsChoosingSide: classSide of: request [
	"What a call like request passes to compile on the side classSide, the class side when true: side, and, since each names a side of its own, the class without its side when it was written as Foo class, and a source without the method's reference or Tonel header it began with."

	| className source startsWithReference |
	className := request stringArgumentNamed: 'class'.
	source := request argumentNamed: 'source' ifAbsent: [ nil ].
	startsWithReference := (self headerIn: source of: request) isNotNil or: [
		                       (MCPTonelMethodSource fromString: source) ifNil: [ false ] ifNotNil: [ :tonel | tonel hasHeader ] ].
	^ String streamContents: [ :stream |
			  (MCPImageLookup namesClassSide: className) ifTrue: [
					  stream << 'class ' << (MCPImageLookup baseNameOf: className) << (startsWithReference
						   ifTrue: [ ', ' ]
						   ifFalse: [ ' and ' ]) ].
			  stream << 'side ' << (self sideNameFor: classSide).
			  startsWithReference ifTrue: [ stream << ' and a source that starts with its selector line' ] ]
]

{ #category : 'metadata' }
MCPToolCompileMethod >> batchArgumentName [

	^ 'source'
]

{ #category : 'metadata' }
MCPToolCompileMethod >> batchSummaryNoun [

	^ 'methods'
]

{ #category : 'metadata' }
MCPToolCompileMethod >> batchSummaryVerb [

	^ 'Compiled'
]

{ #category : 'private - batch' }
MCPToolCompileMethod >> batchTargetsOf: aRequest [
	"Each source, and each method of a source that writes several as a Tonel file does, as a page class_get answers does, so that each compiles as its own."

	^ ((super batchTargetsOf: aRequest) asArray flatCollect: [ :each | self sourcesHeldBy: each ]) flatCollect: [ :each |
		  (MCPTonelMethodSource methodTextsIn: each) ifEmpty: [ { each } ] ]
]

{ #category : 'private' }
MCPToolCompileMethod >> changeSummaryVerbFor: changeKindString [

	changeKindString = 'created' ifTrue: [ ^ 'Created' ].
	changeKindString = 'replaced' ifTrue: [ ^ 'Replaced' ].
	^ 'Changed'
]

{ #category : 'private - execution' }
MCPToolCompileMethod >> checkArguments: request [
	"A side that says the other one than the class name is refused."

	self classNameAndSideOf: request do: [ :className :classSide :sideGiven |  ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> classlessHeaderIn: aLine source: aSource of: request [
	"The method's reference aLine is when it leaves out the class, as class>>dailyRation and >>dailyRation do, read as naming the call's class: the first on the class side, the second on the side the call names. nil when aLine begins with neither, or when the source parses as written, as a method named >> does."

	| namesClassSide |
	namesClassSide := (aLine beginsWith: 'class') and: [ (aLine allButFirst: 'class' size) trimLeft beginsWith: '>>' ].
	(namesClassSide or: [ aLine beginsWith: '>>' ]) ifFalse: [ ^ nil ].
	(self methodNodeOf: aSource) ifNotNil: [ :methodNode | ^ nil ].
	^ self classNameAndSideOf: request do: [ :className :classSide :sideGiven |
			  MCPMethodReference fromString: (String streamContents: [ :stream |
						   stream << className.
						   (namesClassSide not and: [ classSide ]) ifTrue: [ stream << ' class' ].
						   stream << ' ' << aLine ]) ]
]

{ #category : 'private' }
MCPToolCompileMethod >> compile: methodSource into: aBehavior classified: protocol of: request do: aBlock [
	"aBlock gets the method as stored, whether it was created or replaced, and the protocol it was in before. The method is reformatted unless format is false, which keeps it as written. Naming no protocol keeps the one the method is in: Pharo's own compile:classified: with nil does not promise that, so it is passed explicitly."

	| changeKind previousProtocolName selector |
	[
		selector := self selectorForMethodSource: methodSource in: aBehavior.
		changeKind := (aBehavior includesSelector: selector)
			              ifTrue: [ 'replaced' ]
			              ifFalse: [ 'created' ].
		previousProtocolName := changeKind = 'replaced' ifTrue: [ self protocolNameOf: aBehavior >> selector ].
		self signalTraitOriginBeforeCompiling: selector in: aBehavior unlessForced: (request booleanArgumentOrDefaultNamed: 'force').
		selector := self
			            creatingPackageOf: protocol
			            extending: aBehavior
			            during: [ aBehavior mcpCompile: methodSource classified: (protocol ifNil: [ previousProtocolName ]) ] ]
		on: self compileFailures
		do: [ :error |
				self
					signalCompileFailure: error
					methodSource: methodSource
					in: aBehavior
					of: request ].
	^ aBlock
		  value: ((request booleanArgumentOrDefaultNamed: 'format')
				   ifTrue: [ self reformattedMethodForBehavior: aBehavior selector: selector ]
				   ifFalse: [ aBehavior >> selector ])
		  value: changeKind
		  value: previousProtocolName
]

{ #category : 'private - results' }
MCPToolCompileMethod >> contentTextForStructuredContent: structuredContent [
	"The summary already names the change and its kind. A critique reads as the line it starts on, what it found and the code there, since its interval counts characters of a source the caller never sees; its description is its rule's generic explanation, the same text on every hit."

	| critiques data |
	data := structuredContent at: #data ifAbsent: [ ^ super contentTextForStructuredContent: structuredContent ].
	^ String streamContents: [ :stream |
			  self summaryAndWarningsOn: stream for: structuredContent.
			  critiques := data at: #critiques ifAbsent: [ #(  ) ].
			  critiques ifNotEmpty: [
					  stream
						  nextPut: Character lf;
						  nextPutAll: 'critiques (line numbers count the method as stored; method_get shows it):'.
					  critiques do: [ :critique | self critiqueTextOn: stream for: critique indent: '  ' ] ] ]
]

{ #category : 'private - results' }
MCPToolCompileMethod >> dataForChange: changeKind [

	^ Dictionary new
		  at: #changeKind put: changeKind;
		  yourself
]

{ #category : 'metadata' }
MCPToolCompileMethod >> defaultExposure [

	^ 'static'
]

{ #category : 'private - header' }
MCPToolCompileMethod >> droppedClosingBracketWarning [
	"A source copied from a Tonel file is whole without it. One that ends so for another reason may lack a part."

	^ 'The source ended with a bracket that closes nothing, alone on its last line, which was dropped as the one a Tonel file ends a method with.'
]

{ #category : 'private - header' }
MCPToolCompileMethod >> droppedHeaderWarning [
	"Generic, so that a batch says it once while each summary names its method."

	^ 'The source began with the method''s reference, which was dropped: a method''s source starts with its selector line.'
]

{ #category : 'private' }
MCPToolCompileMethod >> extensionPackageWarningsFor: aCompiledMethod [
	"An extension protocol names a package. Where no package of that name is loaded, Pharo files the method in the loaded package the name begins with, as Monticello read *Package-subcategory, and creates the package only where none does. An export writes it into that package: a method meant for a package this image lacks, such as one for another Pharo version, would join the other package without a word. A subcategory may be meant, which only the caller knows. A method of a class in no package, which Pharo 11 and before allow, is in no package either."

	| named package protocolName |
	protocolName := self protocolNameOf: aCompiledMethod.
	(protocolName isNotNil and: [ protocolName beginsWith: '*' ]) ifFalse: [ ^ #(  ) ].
	package := aCompiledMethod package ifNil: [ ^ #(  ) ].
	named := protocolName allButFirst.
	(named sameAs: package name) ifTrue: [ ^ #(  ) ].
	^ { (String streamContents: [ :stream |
			   stream << 'No package ' << named << ' is loaded, so Pharo filed it in ' << package name
			   << ', the package that protocol''s name begins with, and an export writes it there. If it belongs to a package ' << named
			   << ', compile it in an image that has that package loaded.' ]) }
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> failureSummaryFor: anError in: aBehaviorOrNil of: request [
	"Names the side compiled into, which a header may have chosen when the call did not, and says when a name it did not find is a slot of the other side."

	| summary |
	summary := self classNameAndSideOf: request do: [ :className :classSide :sideGiven |
			           self
				           failureMessage: 'Unable to compile method on ' , (self
						            classReferenceNameFor: className
						            classSide: (aBehaviorOrNil ifNil: [ classSide ] ifNotNil: [ :behavior | behavior isClassSide ]))
				           error: anError ].
	^ (self otherSideSlotTextFor: anError in: aBehaviorOrNil of: request)
		  ifNil: [ summary ]
		  ifNotNil: [ :slotText | String streamContents: [ :stream | stream << summary << '. ' << slotText ] ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> firstLineEndIn: aSource [
	"Where the source's first line ends, at its first CR or LF; zero when it is one line."

	^ aSource asString findFirst: [ :each | each = Character cr or: [ each = Character lf ] ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> firstLineOf: aSource [
	"The source's first line as written, without the spaces around it."

	| end |
	end := self firstLineEndIn: aSource.
	^ (end isZero
		   ifTrue: [ aSource asString ]
		   ifFalse: [ aSource asString first: end - 1 ]) trimBoth
]

{ #category : 'private - schema' }
MCPToolCompileMethod >> forceSchemaProperty [
	"Compiling has one more thing to force than the other mutations: a method the class got from a trait. Overriding one is Pharo's own move, and the override lands in the source of the class, so the caller is allowed it once they say so."

	^ self
		  booleanSchemaPropertyNamed: 'force'
		  description: 'Continue through refactoring warnings instead of stopping, and override a method the class gets from a trait.'
		  default: false
]

{ #category : 'private - header' }
MCPToolCompileMethod >> headerIn: aSource of: request [
	"The method's reference a source begins with, as in ZooLion >> #dailyRation, read the way method_get reads one, or without its class, as in class>>dailyRation; nil when the source begins with the method's own selector line. Comments may come before it. A real method cannot begin with a reference: a body cannot start with a binary operator, Name >> parses only as a method named Name sending >>, and a reference needs one capitalised word, or class, before its separator. The one exception is a method named >>, which a source that parses as written is."

	| line |
	aSource ifNil: [ ^ nil ].
	line := self headerLineOf: aSource.
	^ (MCPMethodReference fromString: line) ifNil: [ self classlessHeaderIn: line source: aSource of: request ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> headerLineOf: aSource [
	"The line a method's reference would be on, as written, without the spaces around it: the line of the source's first token, past the comments and blank lines it may begin with, as when a category is written above the method."

	| source |
	source := aSource asString.
	^ self firstLineOf: (source allButFirst: (OCScanner on: source readStream) next start - 1)
]

{ #category : 'private - batch' }
MCPToolCompileMethod >> isOneJSONString: aString [
	"Whether the double quote aString begins with is closed by its last character, and by none before. A method that begins and ends with a comment closes it earlier."

	| escaped |
	(aString size > 2 and: [ aString first = $" and: [ aString last = $" ] ]) ifFalse: [ ^ false ].
	escaped := false.
	aString from: 2 to: aString size - 1 do: [ :each |
			(each = $" and: [ escaped not ]) ifTrue: [ ^ false ].
			escaped := each = $\ and: [ escaped not ] ].
	^ escaped not
]

{ #category : 'private' }
MCPToolCompileMethod >> isUnclassified: aCompiledMethod [

	^ (self protocolNameOf: aCompiledMethod)
		  ifNil: [ true ]
		  ifNotNil: [ :protocolName | protocolName = Protocol unclassified asString ]
]

{ #category : 'private - batch' }
MCPToolCompileMethod >> jsonValueOf: aString [
	"The value that is the whole of aString, its lines ended as those of a call are when it enters the image, or nil when aString is not one JSON value. The reader stops behind the first value and says nothing of the rest."

	| stream value |
	stream := aString readStream.
	value := [ STONJSON fromStream: stream ]
		         on: Error
		         do: [ ^ nil ].
	stream skipSeparators.
	stream atEnd ifFalse: [ ^ nil ].
	^ MCPLineEndings entering: value
]

{ #category : 'private' }
MCPToolCompileMethod >> methodNodeOf: aString [
	"The method aString parses as, or nil when it is not one whole method. It reads the source before another method or before misplaced temporaries, and a header's selector line, which width:height:color: and >= are not when they leave out their argument names. The parser is the one selectorForMethodSource:in: uses; Pharo 12 and later signal the error after the block unless it returns."

	^ OCParser parseMethod: aString onError: [ :message :position | ^ nil ]
]

{ #category : 'private - execution' }
MCPToolCompileMethod >> mutateWith: request [
	"Compile the source into the class the call names, and answer whether the method was created or replaced, and what its critiques find in it as stored once the call has compiled every source."

	| behavior changeKind compiledMethod data headerWarnings namedProtocol previousProtocolName |
	^ self
		  executeMutationAction: 'compile'
		  force: (request booleanArgumentOrDefaultNamed: 'force')
		  requestedContext: (self requestedContextFor: request)
		  work: [
				  self targetAndSourceOf: request do: [ :targetBehavior :methodSource :protocol :warnings |
						  behavior := targetBehavior.
						  headerWarnings := warnings.
						  namedProtocol := protocol.
						  self
							  compile: methodSource
							  into: behavior
							  classified: protocol
							  of: request
							  do: [ :method :kind :previousProtocol |
									  compiledMethod := method.
									  changeKind := kind.
									  previousProtocolName := previousProtocol ] ] ]
		  successResult: [ :warningMessages |
				  data := self dataForChange: changeKind.
				  MCPPostBatchActions defer: [ self addCritiquesOf: compiledMethod to: data ].
				  self
					  successResultText: (self
							   summaryFor: changeKind
							   of: compiledMethod
							   named: (self methodReferenceForBehavior: behavior selector: compiledMethod selector)
							   from: previousProtocolName)
					  data: data
					  warnings:
					  warningMessages , headerWarnings
					  , (self protocolWarningsFor: compiledMethod named: namedProtocol from: previousProtocolName) ]
		  failureSummary: [ :error | self failureSummaryFor: error in: behavior of: request ]
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> nodeDeclaringTemporariesAfter: aString [
	"The method or block whose statement aString ends with, past blanks and comments: the innermost block aString leaves open, or the method when it leaves none, found in the method aString parses as once what it leaves open is closed. nil when aString does not end with a statement's period, when the innermost thing it leaves open is not a block, as a brace array is not, or when it does not parse."

	| methodNode openers tokens |
	tokens := self tokensIn: aString.
	(tokens isNotEmpty and: [ tokens last isSpecial and: [ tokens last value = $. ] ]) ifFalse: [ ^ nil ].
	openers := OrderedCollection new.
	tokens do: [ :token |
			(token isLiteralArrayToken or: [ token isSpecial and: [ '([{' includes: token value ] ])
				ifTrue: [ openers addFirst: token ]
				ifFalse: [ (token isSpecial and: [ ')]}' includes: token value ]) ifTrue: [ openers ifNotEmpty: [ openers removeFirst ] ] ] ].
	methodNode := self methodNodeOf:
		              aString , (String withAll: (openers collect: [ :each | ')]}' at: ('([{' indexOf: each value asString last) ])).
	methodNode ifNil: [ ^ nil ].
	openers ifEmpty: [ ^ methodNode ].
	^ methodNode allChildren detect: [ :each | each isBlock and: [ each left = openers first start ] ] ifNone: [ nil ]
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> otherSideSlotTextFor: anError in: aBehaviorOrNil of: request [
	"When the name anError found undeclared is a slot of the other side of aBehaviorOrNil's class or of a superclass, what to do about it; nil otherwise. The source alone does not show which side it was written for. A class side's own slots are its class's, not the ones every class has from Class."

	| name slotName |
	aBehaviorOrNil ifNil: [ ^ nil ].
	name := self undeclaredVariableNameFor: (self mutationFailureCauseFor: anError).
	name ifNil: [ ^ nil ].
	slotName := name asSymbol.
	^ aBehaviorOrNil instanceSide withAllSuperclasses
		  detect: [ :each |
				  (aBehaviorOrNil isClassSide
					   ifTrue: [ each ]
					   ifFalse: [ each classSide ]) slots anySatisfy: [ :slot | slot name = slotName ] ]
		  ifFound: [ :owner |
				  self
					  textForSlotNamed: name
					  of: owner
					  compiledOnClassSide: aBehaviorOrNil isClassSide
					  for: request ]
		  ifNone: [ nil ]
]

{ #category : 'private' }
MCPToolCompileMethod >> protocolNameOf: aCompiledMethod [

	^ aCompiledMethod protocolName ifNotNil: [ :protocolName | protocolName asString ]
]

{ #category : 'private' }
MCPToolCompileMethod >> protocolWarningsFor: aCompiledMethod named: aProtocolNameOrNil from: previousProtocolName [
	"What filing the method did that nobody asked for: no protocol, or a package other than the one its extension protocol names."

	^ (self unclassifiedWarningsFor: aCompiledMethod named: aProtocolNameOrNil from: previousProtocolName)
	  , (self extensionPackageWarningsFor: aCompiledMethod)
]

{ #category : 'private - header' }
MCPToolCompileMethod >> refusalOfHeader: aLine passingClassSide: aBoolean [
	"What a source that begins with the method's reference aLine, which is not dropped, is to begin with instead. When aBoolean is true, the header named the class side and the call did not, and the selector line that replaces the header cannot say it."

	^ String streamContents: [ :stream |
			  stream << 'The source begins with ' << aLine
			  <<
			  ', a method''s reference. Start it with the method''s selector line, argument names included, then its body; class and side say where it goes.'.
			  aBoolean ifTrue: [ stream << ' The header named the class side, so pass side class.' ] ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> refusalOfTonelHeader: aTonelMethod className: aClassName side: aBoolean [
	"What a Tonel method whose header names another class or side than the call compiles into, the class side when aBoolean is true, is to do instead."

	^ String streamContents: [ :stream |
			  stream << 'The source is the Tonel method ' << aTonelMethod header << ', which goes in ' << aTonelMethod className.
			  aTonelMethod classSide ifTrue: [ stream << ' class' ].
			  stream << ', but the call compiles into ' << aClassName << ' on the ' << (self sideNameFor: aBoolean)
			  << ' side. Pass the class and side its header names, or correct the header.' ]
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> requestedContextFor: request [
	"The class without its side, and the side."

	^ self classNameAndSideOf: request do: [ :className :classSide :sideGiven |
			  {
				  (#class -> className).
				  (#side -> (self sideNameFor: classSide)) } asDictionary ]
]

{ #category : 'private' }
MCPToolCompileMethod >> selectorForMethodSource: methodSourceString in: aBehavior [

	| methodNode |
	methodNode := OCParser parseMethod: methodSourceString.
	self signalBlockingCritiquesForMethodNode: methodNode in: aBehavior.
	^ methodNode selector
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> selectorLineStartingAMethodIn: aLine [
	"The selector line aLine starts a method with, parsed as a method, or nil: from its first column, aLine holds a whole selector line and nothing else, or the method's reference followed by one, as method_get prints a method."

	| node |
	(aLine isEmpty or: [ aLine first isSeparator ]) ifTrue: [ ^ nil ].
	node := self methodNodeOf:
		        ((MCPMethodReference fromString: aLine) ifNil: [ aLine ] ifNotNil: [ :reference | reference selector ]).
	(node isNotNil and: [ node body statements isEmpty and: [ node pragmas isEmpty ] ]) ifFalse: [ ^ nil ].
	^ node
]

{ #category : 'private - header' }
MCPToolCompileMethod >> signalClassDefinitionIn: aSource of: request [
	"A source whose first token, past the comments and blank lines above it, opens a Tonel class, trait or extension definition is a class definition, which class_create and class_update take: it is refused before anything is compiled."

	| line |
	aSource isString ifFalse: [ ^ self ].
	line := [ self headerLineOf: aSource ]
		        on: Error
		        do: [ ^ self ].
	(line matchesRegex: '(Class|Trait|Extension)\s*\{.*') ifFalse: [ ^ self ].
	MCPCommandError signalMethodSourceClassDefinition: line className: (request stringArgumentNamed: 'class')
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> signalCompileFailure: anError methodSource: methodSource in: aBehaviorOrNil of: request [
	"A failure at or after a line that starts another method says that the source holds several, rather than what the compiler made of the second where it meets the first. A failure at temporaries declared after a statement says where they go."

	anError mcpCommandErrorDo: [ :commandError | commandError signal ] otherwise: [ :compileError |
			| commandError |
			commandError := self
				                commandErrorForCompileFailure: compileError
				                methodSource: methodSource
				                requestedContext: (self requestedContextFor: request)
				                summary: (self failureSummaryFor: compileError in: aBehaviorOrNil of: request).
			commandError details at: #line ifPresent: [ :line |
					self
						anotherMethodIn: methodSource
						upToLine: line
						do: [ :selectorLineNode :lineNumber | self signalSeveralMethodsFrom: selectorLineNode atLine: lineNumber ] ].
			commandError details at: #position ifPresent: [ :position |
					(self temporariesAfterAStatementTextIn: methodSource at: position) ifNotNil: [ :text |
						commandError messageText: (String streamContents: [ :stream | stream << commandError messageText << '. ' << text ]) ] ].
			commandError signal ]
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> signalSeveralMethodsFrom: aSelectorLineNode atLine: aLineNumber [
	"A source holding more than one method is refused, naming the line the second begins on. Nothing is compiled."

	| selector |
	selector := aSelectorLineNode selector asString.
	^ MCPCommandError
		  signalErrorCode: #MethodSourceHoldsSeveralMethods
		  message: (String streamContents: [ :stream |
					   stream << 'The source holds more than one method: ' << selector << ' starts another at line ' << aLineNumber printString
					   << '. Pass each method as its own string in a source array.' ])
		  details: {
				  (#line -> aLineNumber).
				  (#nextSelector -> selector) } asDictionary
]

{ #category : 'private - header' }
MCPToolCompileMethod >> source: aSource holdsNoBodyAfterSelectorLine: aSelectorLineNodeOrNil [
	"Whether a source that begins with a header holds nothing else: only blanks follow its first line, and its selector line, parsed as aSelectorLineNodeOrNil when it is a whole first line, holds no statement or pragma of its own, as #fail or foo: a do not. Such a source names a method rather than writing it."

	| end |
	end := self firstLineEndIn: aSource.
	(end isZero or: [ (aSource asString allButFirst: end) allSatisfy: [ :each | each isSeparator ] ]) ifFalse: [ ^ false ].
	^ aSelectorLineNodeOrNil isNil or: [
		  aSelectorLineNodeOrNil body statements isEmpty and: [ aSelectorLineNodeOrNil pragmas isEmpty ] ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> source: aSource withSelectorLine: aSelectorLine [
	"The source with its header replaced by its selector line. The rest is kept from the first line ending on, so the lines keep their numbers and an error in the body reports its own line."

	| end |
	end := self firstLineEndIn: aSource.
	end isZero ifTrue: [ ^ aSelectorLine ].
	^ aSelectorLine , (aSource asString allButFirst: end - 1)
]

{ #category : 'private - header' }
MCPToolCompileMethod >> sourceWithoutUnopenedClosingBracket: aSource [
	"aSource without a last bracket that closes nothing, as a method copied from a Tonel file keeps the one closing it, alone on its line. Only a source that does not parse as written, and parses without its last bracket, loses it: a method ending with a block keeps its own. One after code on its line is no such bracket, but a mistake in the code, which the compiler refuses."

	| trimmed |
	(aSource isString and: [ aSource trimRight endsWith: ']' ]) ifFalse: [ ^ aSource ].
	trimmed := aSource trimRight allButLast trimRight: [ :each | each = Character space or: [ each = Character tab ] ].
	(trimmed isNotEmpty and: [ String crlf includes: trimmed last ]) ifFalse: [ ^ aSource ].
	(self methodNodeOf: aSource) ifNotNil: [ ^ aSource ].
	trimmed := trimmed trimRight.
	^ (self methodNodeOf: trimmed) ifNil: [ aSource ] ifNotNil: [ trimmed ]
]

{ #category : 'private - batch' }
MCPToolCompileMethod >> sourcesHeldBy: aString [
	"The sources aString holds when it is a JSON string, or a JSON list of strings, written as a string once more, as some callers write it; otherwise aString itself, which then fails to compile whole. No method begins with a bracket, and none is a comment alone, so neither form is ever a method."

	| held |
	((aString beginsWith: '[') or: [ self isOneJSONString: aString ]) ifFalse: [ ^ { aString } ].
	held := (self jsonValueOf: aString) ifNil: [ ^ { aString } ].
	held isString ifTrue: [ ^ { held } ].
	^ (held isArray and: [ held isNotEmpty and: [ held allSatisfy: [ :each | each isString ] ] ])
		  ifTrue: [ held ]
		  ifFalse: [ { aString } ]
]

{ #category : 'private' }
MCPToolCompileMethod >> summaryFor: changeKind of: aCompiledMethod named: methodReference from: previousProtocolName [
	"A method that changed protocol says so. Before protocol was optional, replacing a method's body meant naming a protocol, and naming another one moved the method without a word. A class-side initialize says that compiling did not run it: Pharo runs one when it loads the class, so what it sets stays as it was until it is run."

	| protocolName |
	protocolName := self protocolNameOf: aCompiledMethod.
	^ String streamContents: [ :stream |
			  stream << (self changeSummaryVerbFor: changeKind) << ' ' << methodReference.
			  (changeKind = 'replaced' and: [ previousProtocolName ~= protocolName ]) ifTrue: [
					  stream << ', moving it from ' << (previousProtocolName ifNil: [ 'no protocol' ]) << ' to '
					  << (protocolName ifNil: [ 'no protocol' ]) ].
			  stream << '.'.
			  (aCompiledMethod methodClass isClassSide and: [ aCompiledMethod selector = #initialize ]) ifTrue: [
					  stream << ' Compiling it does not run it: Pharo runs it when it loads the class. Evaluate '
					  << aCompiledMethod methodClass instanceSide name << ' initialize to run it now.' ] ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> target: aBehavior forHeader: aReference source: aSource of: request [
	"The behaviour a source that begins with the method's reference aReference compiles into. The header is dropped only when it is the source's first line, names the call's class and side, and a whole method follows its separator: dropping any other would compile where the call did not say, leave the body's arguments undeclared, empty a method, or leave what came before it above the selector line. Otherwise nothing is compiled. When the call gave no side, the header's is used."

	| line selectorLineNode targetSide |
	line := self headerLineOf: aSource.
	^ self classNameAndSideOf: request do: [ :className :classSide :sideGiven |
			  targetSide := sideGiven
				                ifTrue: [ classSide ]
				                ifFalse: [ aReference classSide ].
			  selectorLineNode := self methodNodeOf: aReference selector.
			  (line = (self firstLineOf: aSource) and: [
					   aReference className = aBehavior instanceSide name asString and: [
							   aReference classSide = targetSide and: [
								   selectorLineNode isNotNil and: [ (self source: aSource holdsNoBodyAfterSelectorLine: selectorLineNode) not ] ] ] ])
				  ifFalse: [
						  MCPCommandError
							  signalMethodSourceHeader: line
							  message:
							  (self refusalOfHeader: line passingClassSide: (aReference classSide and: [ (sideGiven and: [ classSide ]) not ]))
							  className: className
							  side: (self sideNameFor: targetSide) ].
			  targetSide
				  ifTrue: [ aBehavior instanceSide classSide ]
				  ifFalse: [ aBehavior instanceSide ] ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> target: aBehavior forTonel: aTonelMethod of: request [
	"The behaviour a Tonel method compiles into: the call's class, on the side the call names or, when it names none, the side the method's header names. A header naming another class, or the other side than the call names, is refused, and nothing is compiled."

	^ self classNameAndSideOf: request do: [ :className :classSide :sideGiven |
			  | targetSide |
			  targetSide := sideGiven
				                ifTrue: [ classSide ]
				                ifFalse: [ aTonelMethod classSide ].
			  (aTonelMethod className = aBehavior instanceSide name asString and: [ aTonelMethod classSide = targetSide ]) ifFalse: [
					  MCPCommandError
						  signalMethodSourceHeader: aTonelMethod header
						  message: (self refusalOfTonelHeader: aTonelMethod className: className side: targetSide)
						  className: className
						  side: (self sideNameFor: targetSide) ].
			  targetSide
				  ifTrue: [ aBehavior instanceSide classSide ]
				  ifFalse: [ aBehavior instanceSide ] ]
]

{ #category : 'private - header' }
MCPToolCompileMethod >> targetAndSourceOf: request do: aBlock [
	"aBlock gets the behavior to compile into, the source to compile, the protocol, and the warnings about what was dropped around the method: a header the source began with, a bracket it ended with. The behavior is the class the call names, on the side it names or, when it names none, the side a header names. A method written as a Tonel file writes it compiles without its header and brackets, its category line giving the protocol when the call names none."

	| behavior droppedWarnings methodSource protocol wholeSource |
	behavior := self
		            classNameAndSideOf: request
		            do: [ :className :classSide :sideGiven | MCPImageLookup compileTargetNamed: className classSide: classSide ].
	methodSource := request argumentNamed: 'source' ifAbsent: [ nil ].
	protocol := request stringArgumentNamed: 'protocol'.
	droppedWarnings := #(  ).
	self signalClassDefinitionIn: methodSource of: request.
	(MCPTonelMethodSource fromString: methodSource) ifNotNil: [ :tonel |
			tonel hasHeader ifTrue: [ behavior := self target: behavior forTonel: tonel of: request ].
			protocol ifNil: [ protocol := tonel category ].
			methodSource := tonel source ].
	(self headerIn: methodSource of: request) ifNotNil: [ :header |
			behavior := self
				            target: behavior
				            forHeader: header
				            source: methodSource
				            of: request.
			methodSource := self source: methodSource withSelectorLine: header selector.
			droppedWarnings := { self droppedHeaderWarning } ].
	wholeSource := self sourceWithoutUnopenedClosingBracket: methodSource.
	wholeSource == methodSource ifFalse: [ droppedWarnings := droppedWarnings copyWith: self droppedClosingBracketWarning ].
	^ aBlock
		  value: behavior
		  value: wholeSource
		  value: protocol
		  value: droppedWarnings
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> temporariesAfterAStatementTextIn: aSource at: aPosition [
	"What to do when the compiler stopped at aPosition on temporaries declared after a statement; nil when it stopped anywhere else. A method or block declares its temporaries before its first statement, so a declaration further down reads as an expression, which cannot begin with a bar. The declaration goes to the method or block it is in, into the temporaries that one already declares."

	| closingBar declaringNode names owner source |
	source := aSource asString.
	(aPosition between: 1 and: source size) ifFalse: [ ^ nil ].
	(source at: aPosition) = $| ifFalse: [ ^ nil ].
	closingBar := source indexOf: $| startingAt: aPosition + 1.
	closingBar isZero ifTrue: [ ^ nil ].
	names := (source copyFrom: aPosition + 1 to: closingBar - 1) substrings.
	(names isNotEmpty and: [ names allSatisfy: [ :each | OCScanner isVariable: each ] ]) ifFalse: [ ^ nil ].
	declaringNode := (self nodeDeclaringTemporariesAfter: (source first: aPosition - 1)) ifNil: [ ^ nil ].
	owner := declaringNode isMethod
		         ifTrue: [ 'method''s' ]
		         ifFalse: [ 'block''s' ].
	^ String streamContents: [ :stream |
			  stream << 'Temporaries are declared before the first statement, but | ' << (' ' join: names)
			  << ' | comes after a statement: '.
			  declaringNode temporaries ifEmpty: [ stream << 'move it above the ' << owner << ' first statement.' ] ifNotEmpty: [
					  stream << 'add '.
					  names allButLast do: [ :each | stream << each ] separatedBy: [ stream << ', ' ].
					  names size > 1 ifTrue: [ stream << ' and ' ].
					  stream << names last << ' to the ' << owner << ' declaration, above its first statement.' ] ]
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> textForSlotNamed: aName of: aClass compiledOnClassSide: classSide for: request [
	"What to do about aName, a slot aClass defines on the side other than the one compiled into, the class side when classSide is true: the methods of the side compiled into do not see it. The way to the other side is what request passes for it."

	| article otherSide |
	otherSide := self sideNameFor: classSide not.
	article := classSide
		           ifTrue: [ 'an' ]
		           ifFalse: [ 'a' ].
	^ String streamContents: [ :stream |
			  stream << aName << ' is ' << article << ' ' << otherSide << '-side slot of ' << aClass name << ', which '
			  << (self sideNameFor: classSide) << '-side methods do not see. Compile this method with '
			  << (self argumentsChoosingSide: classSide not of: request) << ', or reach ' << aName << ' through ' << article << ' '
			  << otherSide << '-side method.' ]
]

{ #category : 'private - errors' }
MCPToolCompileMethod >> tokensIn: aString [
	"The tokens aString scans as, without its comments."

	| scanner |
	scanner := OCScanner on: aString readStream.
	^ Array streamContents: [ :stream | [ scanner atEnd ] whileFalse: [ stream nextPut: scanner next ] ]
]

{ #category : 'private - specs' }
MCPToolCompileMethod >> toolSpec [

	^ {
		  (#title -> 'Compile Method').
		  (#description -> 'Add or replace methods in a class from their full source, selector line included.').
		  (#action -> 'compile').
		  (#inputProperties -> {
			   (self schemaPropertyNamed: 'class' type: 'string' description: 'The class to compile into.').
			   (self targetSideSchemaPropertyDescribedAs: 'Which side to compile into.').
			   (self
				    stringOrArraySchemaNamed: 'source'
				    description:
				    'Full method source, selector line included, or several for the same class. When protocol is omitted, a line { #category : ''name'' } above a source gives that method its own protocol.'
				    itemDescription: nil).
			   (self
				    schemaPropertyNamed: 'protocol'
				    type: 'string'
				    description:
				    'Protocol for every method of the call. When omitted, a source''s category line gives its protocol, else a replaced method keeps its own. Extension methods take *Package-Name.').
			   self forceSchemaProperty.
			   (self formatSchemaPropertyDescribedAs:
				    'Reformat each method with its package''s formatter. False keeps the source as written, only trimming the whitespace it begins and ends with.') }).
		  (#requiredProperties -> #( 'class' 'source' )) } asDictionary
]

{ #category : 'private' }
MCPToolCompileMethod >> unclassifiedWarningsFor: aCompiledMethod named: aProtocolNameOrNil from: previousProtocolName [
	"Nobody chose to file a method as unclassified: it is what is left when no protocol was named for it, or when the protocol named the method's own package, which a method cannot extend. The compile that files it there says so, and how to name one, for the call or for that source alone; a replace that names none and leaves it there does not say it again. The summary above the warning names the method, and a batch says a warning its methods share once, so the warning does not name it again."

	| namesItsPackage |
	namesItsPackage := aProtocolNameOrNil isNotNil and: [ aProtocolNameOrNil beginsWith: '*' ].
	((self isUnclassified: aCompiledMethod) and: [ namesItsPackage or: [ previousProtocolName ~= Protocol unclassified asString ] ])
		ifFalse: [ ^ #(  ) ].
	^ { (String streamContents: [ :stream |
			   namesItsPackage
				   ifTrue: [
				   stream << 'The class is in the package ' << aProtocolNameOrNil << ' names, and a method cannot extend its own package' ]
				   ifFalse: [ stream << 'No protocol was named' ].
			   stream << ', so it is filed under ''' << Protocol unclassified asString
			   << '''. Name one with protocol, or for one source with a line { #category : ''name'' } above it.' ]) }
]
