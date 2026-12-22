"
Profiles code: runs it as evaluate runs code, under MessageTally, and answers where its time goes, as MCPProfile reads it.
"
Class {
	#name : 'MCPToolRunProfile',
	#superclass : 'MCPTool',
	#category : 'MCP-IDE-Tools',
	#package : 'MCP-IDE',
	#tag : 'Tools'
}

{ #category : 'metadata' }
MCPToolRunProfile class >> groupName [

	^ self runtimeGroupName
]

{ #category : 'metadata' }
MCPToolRunProfile class >> toolName [

	^ 'profile_run'
]

{ #category : 'metadata' }
MCPToolRunProfile >> additionalKeywords [

	^ #( 'profiler' 'performance' 'slow' 'speed' 'time' 'sampling' 'benchmark' 'hotspot' 'bottleneck' 'MessageTally' )
]

{ #category : 'metadata' }
MCPToolRunProfile >> buildInputSchema [

	^ MCPStructureInputSchema
		  properties: {
				  (self
					   schemaPropertyNamed: 'code'
					   type: 'string'
					   description:
					   'Smalltalk code to profile. As in a Playground, a lowercase name it assigns without declaring is a variable of this call.').
				  ((self
					    integerSchemaPropertyNamed: 'runs'
					    description:
						    'Run the code this many times, every run sampled. Left out, it runs twice unsampled, to warm up and to count the bytes a warm run allocates, then again and again for about two seconds.')
					   minimum: 1;
					   yourself).
				  ((self
					    integerSchemaPropertyNamed: 'timeoutSeconds'
					    description: self evaluateTool timeoutSecondsDescription
					    default: self evaluateTool defaultTimeoutSeconds)
					   minimum: 1;
					   maximum: self evaluateTool maximumTimeoutSeconds;
					   yourself) }
		  required: #( 'code' )
]

{ #category : 'private - results' }
MCPToolRunProfile >> contentTextForStructuredContent: structuredContent [
	"A profile reads as its summary, then each method's share, the percent before the method, as the profile ranks them. Code that did not end reads as evaluate's answer for it."

	| data |
	data := structuredContent at: #data ifAbsent: [ ^ self evaluateTool contentTextForStructuredContent: structuredContent ].
	^ String streamContents: [ :stream |
			  self summaryAndWarningsOn: stream for: structuredContent.
			  self shares: (data at: #methods) labelled: 'Each method''s share of the samples, with what it calls:' on: stream.
			  self shares: (data at: #ownShares) labelled: 'Each method''s own share:' on: stream ]
]

{ #category : 'private - results' }
MCPToolRunProfile >> dataFor: aProfile [

	| data |
	data := Dictionary new.
	data at: #runs put: aProfile runs.
	data at: #samples put: aProfile samples.
	data at: #milliseconds put: aProfile milliseconds.
	data at: #gcMilliseconds put: aProfile gcMilliseconds.
	aProfile allocatedBytes ifNotNil: [ :bytes | data at: #allocatedBytes put: bytes ].
	aProfile through ifNotNil: [ :method |
			data at: #through put: (self nameOf: method).
			data at: #throughPercent put: aProfile throughShare ].
	aProfile throughCaller ifNotNil: [ :method | data at: #throughCaller put: (self nameOf: method) ].
	data at: #methods put: (self sharesFor: aProfile methods).
	data at: #ownShares put: (self sharesFor: aProfile ownTimes).
	^ data
]

{ #category : 'metadata' }
MCPToolRunProfile >> description [

	^ 'Run Smalltalk code under a sampling profiler and answer where its time goes: the frame every sample went through, each method''s share of the samples below it, what it calls included, and each method''s own share; and how many bytes a run allocates.'
]

{ #category : 'private' }
MCPToolRunProfile >> evaluateTool [
	"The code runs as evaluate runs code, so its limits, and what a call answers for code that did not end, are evaluate's."

	^ MCPToolEvaluate new
]

{ #category : 'executing' }
MCPToolRunProfile >> executeWithRequest: request [

	^ self executeRequest: request do: [ self resultFor: request ] onError: [ :error |
			  self errorResultFor: error otherwise: [ :toolError |
				  self errorResultText: toolError mcpMessageText code: self unexpectedErrorCode details: (self errorDetailsFor: toolError) ] ]
]

{ #category : 'private - results' }
MCPToolRunProfile >> fewSamples [
	"Under this many, a method at the 5% a share is listed from holds a couple of dozen samples, which is noise."

	^ 500
]

{ #category : 'private - results' }
MCPToolRunProfile >> nameOf: aMethod [

	^ self methodReferenceTextFor: (self recordFor: aMethod)
]

{ #category : 'private - results' }
MCPToolRunProfile >> printBytes: anInteger on: aStream [
	"Three digits that mean something, in the unit that keeps them under 1024 once rounded: 512 bytes, 20.0 KB, 1.20 MB, and 1.00 MB rather than 1024 KB."

	| size |
	anInteger < 1024 ifTrue: [
			^ aStream
				  print: anInteger;
				  nextPutAll: ' bytes' ].
	size := anInteger.
	#( 'KB' 'MB' 'GB' ) do: [ :unit |
			size := size / 1024.
			(size rounded < 1024 or: [ unit = 'GB' ]) ifTrue: [
					self printThreeDigits: size on: aStream.
					^ aStream
						  space;
						  nextPutAll: unit ] ]
]

{ #category : 'private - results' }
MCPToolRunProfile >> printThreeDigits: aNumber on: aStream [
	"Three digits that mean something: 152, 20.0, 1.53, 0.214. The places follow the value once rounded, so 9.996 prints as 10.0, not 10.00."

	| places |
	places := aNumber >= 99.95
		          ifTrue: [ 0 ]
		          ifFalse: [
				          aNumber >= 9.995
					          ifTrue: [ 1 ]
					          ifFalse: [
							          aNumber >= 0.9995
								          ifTrue: [ 2 ]
								          ifFalse: [ 3 ] ] ].
	places = 0 ifTrue: [ ^ aStream print: aNumber rounded ].
	aStream nextPutAll: (aNumber printShowingDecimalPlaces: places)
]

{ #category : 'private - results' }
MCPToolRunProfile >> recordFor: aMethod [
	"A method as every MCP answer names one."

	| record |
	record := Dictionary new.
	record at: #class put: aMethod methodClass instanceSide name asString.
	record at: #selector put: aMethod selector asString.
	aMethod methodClass isMeta ifTrue: [ record at: #side put: 'class' ].
	^ record
]

{ #category : 'executing' }
MCPToolRunProfile >> resultFor: request [

	^ self resultForEvaluation: ((MCPProfileEvaluation
			    code: (request stringArgumentNamed: 'code')
			    timeLimit: (request integerArgumentOrDefaultNamed: 'timeoutSeconds')
			    previewLimit: self evaluateTool resultPreviewCharacterLimit)
			   runs: (request integerArgumentOrDefaultNamed: 'runs');
			   execute)
]

{ #category : 'private - results' }
MCPToolRunProfile >> resultForEvaluation: anEvaluation [
	"The profile, or what evaluate answers for code that did not end, with advice of its own on code stopped at its limit."

	| answer details |
	anEvaluation ending = #value ifTrue: [ ^ self resultForProfile: anEvaluation answer warnings: anEvaluation warnings ].
	anEvaluation ending = #stopped ifFalse: [ ^ self evaluateTool answerFor: anEvaluation ].
	answer := (self evaluateTool answerFor: anEvaluation) structuredContent.
	details := (answer at: #error) copy.
	details at: #hint put: (self stoppedHintLinesFor: anEvaluation).
	^ self errorResultText: (answer at: #summary) details: details
]

{ #category : 'private - results' }
MCPToolRunProfile >> resultForProfile: aProfile warnings: someWarnings [

	^ self
		  successResultText: (self summaryFor: aProfile)
		  data: (self dataFor: aProfile)
		  warnings: someWarnings , (self warningsFor: aProfile)
]

{ #category : 'private - results' }
MCPToolRunProfile >> shares: someRecords labelled: aLabel on: aStream [

	someRecords ifEmpty: [ ^ self ].
	aStream
		nextPut: Character lf;
		nextPutAll: aLabel.
	someRecords do: [ :each |
			aStream
				nextPut: Character lf;
				nextPutAll: '  ';
				print: (each at: #percent);
				nextPutAll: '% ';
				nextPutAll: (self methodReferenceTextFor: each) ]
]

{ #category : 'private - results' }
MCPToolRunProfile >> sharesFor: someShares [

	^ someShares collect: [ :each |
			  (self recordFor: each key)
				  at: #percent put: each value;
				  yourself ]
]

{ #category : 'private - results' }
MCPToolRunProfile >> stoppedHintLinesFor: anEvaluation [
	"Fewer runs take less time, when there were several; work longer than any call is profiled in a fork, as evaluate runs longer work."

	| runsLines |
	runsLines := anEvaluation runs
		             ifNil: [ #( 'Left out, runs ran the code twice to warm up, then again and again: runs: 1 runs it once.' ) ]
		             ifNotNil: [ :count |
				             count > 1
					             ifTrue: [ #( 'Fewer runs take less time.' ) ]
					             ifFalse: [ #(  ) ] ].
	^ runsLines , 'Profile longer work in a forked process that writes the profile to a file:
[ | file profile |
	file := FileLocator imageDirectory / ''profile.txt''.
	file ensureDelete.
	profile := [ MCPProfile of: [ "the work" ] runs: 1 ] on: Error do: [ :error | error description ].
	file writeStreamDo: [ :out | out print: profile ] ]
		forkAt: Processor userBackgroundPriority
		named: ''profile''
The file appears when the work ends; read it in a later call.' lines
]

{ #category : 'private - results' }
MCPToolRunProfile >> summaryFor: aProfile [
	"How many samples over how many runs, how long a run took and how much of it went in collecting garbage, how many bytes the second, unsampled, run allocated, then the deepest of the frames below the code that pass nearly all their caller's samples on, and the share it holds. When that method came with the image, the nearest caller that did not is named before it."

	^ String streamContents: [ :stream |
			  stream << (self textForCount: aProfile samples noun: 'sample') << ' over ' << (self textForCount: aProfile runs noun: 'run')
			  << ', '.
			  self printThreeDigits: aProfile millisecondsPerRun on: stream.
			  stream << ' ms a run, ' << aProfile gcPercent printString << '% in GC.'.
			  aProfile allocatedBytes ifNotNil: [ :bytes |
					  stream << ' The second run, unsampled, allocated '.
					  self printBytes: bytes on: stream.
					  stream << '.' ].
			  aProfile through ifNotNil: [ :method |
					  aProfile throughShare = 100
						  ifTrue: [ stream << ' Every sample' ]
						  ifFalse: [ stream << ' ' << aProfile throughShare printString << '% of the samples' ].
					  stream << ' went through '.
					  aProfile throughCaller ifNotNil: [ :caller | stream << (self nameOf: caller) << ', then ' ].
					  stream << (self nameOf: method) << '.' ] ]
]

{ #category : 'private - results' }
MCPToolRunProfile >> textFor: aProfile [
	"What a call answers for aProfile, which it prints as."

	^ (self resultForProfile: aProfile warnings: #(  )) content first text
]

{ #category : 'metadata' }
MCPToolRunProfile >> title [

	^ 'Run Profile'
]

{ #category : 'private - results' }
MCPToolRunProfile >> warningsFor: aProfile [
	"A share of a few samples is not a measurement, and a sample shows where code computes, never where it waits. The sampler takes none while the VM collects garbage either, so the time it took is compared with the samples."

	| computing warnings |
	warnings := OrderedCollection new.
	aProfile samples < self fewSamples ifTrue: [
			warnings add: (String streamContents: [ :stream |
						 stream << 'Only ' << (self textForCount: aProfile samples noun: 'sample')
						 << ', too few for shares to rank methods: run the code more times.' ]) ].
	computing := aProfile milliseconds - aProfile gcMilliseconds.
	aProfile samples * 2 < computing ifTrue: [
			warnings add: (String streamContents: [ :stream |
						 stream << 'The code computed for about ' << aProfile samples printString << ' of the ' << computing printString
						 << ' ms it took'.
						 aProfile gcMilliseconds > 0 ifTrue: [ stream << ' outside GC' ].
						 stream << ', and waited the rest, which no sample shows.' ]) ].
	^ warnings asArray
]
