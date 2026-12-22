"
Where the time of some code goes, as a sampler sees it: MessageTally spies on the code's process, and this reads its tree and keeps what a profile says, the tree itself left behind.

- the samples taken in the code, over how many runs, how long a run took, and the share of that spent collecting garbage;
- the deepest frame every sample went through, past what runs the code: a test's SUnit frames, a tool's dispatch; and, when its method came with the image, the nearest caller that did not come with it;
- each method's share of the samples below it, what it calls included, a block counted as its method, and a method once on each path, down to 5%;
- each method's own share, the samples taken in it, down to 2%.

MCPProfile of: [ ... ] runs the code twice unsampled, to warm the JIT and count the bytes a warm run allocates, then again and again for about two seconds; of:runs: runs it exactly so often. It prints as profile_run answers.
"
Class {
	#name : 'MCPProfile',
	#superclass : 'Object',
	#instVars : [
		'runs',
		'milliseconds',
		'gcMilliseconds',
		'samples',
		'through',
		'methods',
		'ownTimes',
		'samplingMilliseconds',
		'throughShare',
		'allocatedBytes',
		'throughCaller'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'profiling' }
MCPProfile class >> of: aBlock [
	"Run aBlock twice, unsampled, so that the JIT is warm and a warm run's bytes are counted, then under the sampler again and again for about two seconds, and answer where its time went."

	^ self new
		  profile: aBlock;
		  yourself
]

{ #category : 'profiling' }
MCPProfile class >> of: aBlock runs: anInteger [
	"Run aBlock anInteger times, every run sampled and no other, and answer where its time went."

	^ self new
		  profile: aBlock runs: anInteger;
		  yourself
]

{ #category : 'private' }
MCPProfile >> addOwnSamplesOf: aFrame to: totals [

	| home own |
	own := aFrame receivers inject: aFrame tally into: [ :rest :each | rest - each tally ].
	own > 0 ifTrue: [
			home := aFrame method method.
			totals at: home put: (totals at: home ifAbsent: [ 0 ]) + own ].
	aFrame receivers do: [ :each | self addOwnSamplesOf: each to: totals ]
]

{ #category : 'private' }
MCPProfile >> addSharesOf: aFrame on: aPath to: totals [

	| home |
	home := aFrame method method.
	(aPath includes: home) ifFalse: [ totals at: home put: (totals at: home ifAbsent: [ 0 ]) + aFrame tally ].
	aPath add: home.
	aFrame receivers do: [ :each | self addSharesOf: each on: aPath to: totals ].
	aPath remove: home
]

{ #category : 'accessing' }
MCPProfile >> allocatedBytes [
	"How many bytes the image allocated during the run before the sampled ones, or nil when every run was sampled: the sampler allocates as it walks the stacks it samples, so a sampled run's count would be mostly the sampler's."

	^ allocatedBytes
]

{ #category : 'private' }
MCPProfile >> allocatedBytes: anInteger [

	allocatedBytes := anInteger
]

{ #category : 'private' }
MCPProfile >> bytesAllocatedBy: aBlock [
	"Run aBlock and answer how many bytes the image allocated meanwhile, from the VM's count of every byte it allocates, its parameter 34."

	| start |
	start := Smalltalk vm parameterAt: 34.
	aBlock value.
	^ (Smalltalk vm parameterAt: 34) - start
]

{ #category : 'private' }
MCPProfile >> callerNotShippedWithTheImageIn: aSpine [
	"The method of the nearest caller compiled since the image shipped, when the deepest frame of aSpine runs a method that came with the image. Nil when the code profiled is nearer: whoever profiles it knows it."

	| caller code |
	(MCPNotUnderstoodNote isShippedWithTheImage: aSpine last method method) ifFalse: [ ^ nil ].
	code := aSpine first method method.
	caller := (aSpine reversed collect: [ :each | each method method ]) detect: [ :each |
		          each == code or: [ MCPNotUnderstoodNote isCompiledSinceTheImageShipped: each ] ].
	^ caller == code
		  ifTrue: [ nil ]
		  ifFalse: [ caller ]
]

{ #category : 'private' }
MCPProfile >> frameOf: aCompiledCode in: aTally [
	"The frame of the code itself, the first that ran aCompiledCode, looked for breadth first among the frames of the code's process: MessageTally roots the frames of other processes beside it, with no process."

	| frames |
	frames := OrderedCollection withAll: (aTally receivers select: [ :each | each process isNotNil ]).
	[ frames isEmpty ] whileFalse: [
			| frame |
			frame := frames removeFirst.
			frame method == aCompiledCode ifTrue: [ ^ frame ].
			frames addAll: frame receivers ].
	^ nil
]

{ #category : 'accessing' }
MCPProfile >> gcMilliseconds [
	"How much of the sampled runs went in collecting garbage."

	^ gcMilliseconds
]

{ #category : 'accessing' }
MCPProfile >> gcPercent [
	"The share of the sampled runs spent collecting garbage, in percent."

	milliseconds = 0 ifTrue: [ ^ 0 ].
	^ (gcMilliseconds * 100 / milliseconds) rounded
]

{ #category : 'initialization' }
MCPProfile >> initialize [

	super initialize.
	samplingMilliseconds := 2000.
	runs := 0.
	milliseconds := 0.
	gcMilliseconds := 0.
	samples := 0.
	methods := #(  ).
	ownTimes := #(  )
]

{ #category : 'accessing' }
MCPProfile >> methods [
	"Each method's share of the samples, what it calls included, as method -> percent, the largest first: all but the code's and those of the frames that pass nearly all their caller's samples on."

	^ methods
]

{ #category : 'accessing' }
MCPProfile >> milliseconds [
	"How long the sampled runs took, all together."

	^ milliseconds
]

{ #category : 'accessing' }
MCPProfile >> millisecondsPerRun [

	runs = 0 ifTrue: [ ^ 0 ].
	^ milliseconds / runs
]

{ #category : 'private' }
MCPProfile >> ownSamplesFrom: aFrame [
	"Each method's samples taken in itself, from aFrame down: a frame's samples less those of the frames it called, a block's counted as its method's."

	| totals |
	totals := OrderedDictionary new.
	self addOwnSamplesOf: aFrame to: totals.
	^ totals
]

{ #category : 'defaults' }
MCPProfile >> ownSharePercent [
	"The least share a method's own samples are listed with."

	^ 2
]

{ #category : 'accessing' }
MCPProfile >> ownTimes [
	"Each method's share of the samples taken in itself, as method -> percent, the largest first."

	^ ownTimes
]

{ #category : 'printing' }
MCPProfile >> printOn: aStream [
	"As profile_run answers."

	aStream nextPutAll: (MCPToolRunProfile new textFor: self)
]

{ #category : 'profiling' }
MCPProfile >> profile: aBlock [
	"Run aBlock twice, unsampled, so that the JIT is warm and a warm run's bytes are counted, then under the sampler again and again for samplingMilliseconds."

	self profile: aBlock entry: aBlock method runs: nil
]

{ #category : 'profiling' }
MCPProfile >> profile: aBlock entry: aCompiledCode runs: anInteger [
	"Run aBlock under the sampler anInteger times, or, when it is nil, twice unsampled, so that the JIT is warm and the bytes a run allocates are counted on the second, past what only a first run does, then again and again for samplingMilliseconds, and read where its time went from the frame of aCompiledCode down, which is the code itself, aBlock or what aBlock runs. The sampler, MessageTally, spies on this process and roots its tree at the block it runs, the frames of other processes beside the code's."

	| count deadline gcStart start tally |
	anInteger ifNil: [
			aBlock value.
			allocatedBytes := self bytesAllocatedBy: aBlock ].
	count := 0.
	tally := MessageTally new.
	tally reportOtherProcesses: false.
	gcStart := Smalltalk vm totalGCTime.
	start := Time millisecondClockValue.
	deadline := start + samplingMilliseconds.
	tally spyEvery: MessageTally defaultPollPeriod on: [
			[
				aBlock value.
				count := count + 1.
				anInteger ifNil: [ Time millisecondClockValue < deadline ] ifNotNil: [ count < anInteger ] ] whileTrue ].
	self runs: count milliseconds: Time millisecondClockValue - start gcMilliseconds: Smalltalk vm totalGCTime - gcStart.
	self read: tally entry: aCompiledCode
]

{ #category : 'profiling' }
MCPProfile >> profile: aBlock runs: anInteger [
	"Run aBlock anInteger times, every run sampled and no other."

	self profile: aBlock entry: aBlock method runs: anInteger
]

{ #category : 'private' }
MCPProfile >> ranked: totals downTo: aPercent [
	"Each method holding at least aPercent of the samples, as method -> percent, the largest first, and methods of equal share in the order they were met."

	^ ((totals associations select: [ :each | each value * 100 >= (samples * aPercent) ]) sort: [ :a :b | a value >= b value ])
		  collect: [ :each | each key -> (each value * 100 / samples) rounded ]
]

{ #category : 'private' }
MCPProfile >> read: aTally entry: aCompiledCode [
	"Keep what the tree says from the frame of aCompiledCode down: the code's samples, the frames that pass nearly all of them on and the share the deepest of those holds, each other method's share, and each method's own share. The tree itself is left behind."

	| code spine |
	code := self frameOf: aCompiledCode in: aTally.
	code ifNil: [ ^ self ].
	samples := code tally.
	samples = 0 ifTrue: [ ^ self ].
	spine := self spineFrom: code.
	spine size > 1 ifTrue: [
			through := spine last method method.
			throughShare := (spine last tally * 100 / samples) rounded.
			throughCaller := self callerNotShippedWithTheImageIn: spine ].
	methods := self
		           ranked: (self sharesBelow: code on: (spine collect: [ :each | each method method ] as: IdentityBag))
		           downTo: self sharePercent.
	ownTimes := self ranked: (self ownSamplesFrom: code) downTo: self ownSharePercent
]

{ #category : 'accessing' }
MCPProfile >> runs [
	"How many times the code ran under the sampler."

	^ runs
]

{ #category : 'private' }
MCPProfile >> runs: aCount milliseconds: aDuration gcMilliseconds: aGCDuration [

	runs := aCount.
	milliseconds := aDuration.
	gcMilliseconds := aGCDuration
]

{ #category : 'accessing' }
MCPProfile >> samples [
	"How many samples were taken in the code."

	^ samples
]

{ #category : 'initialization' }
MCPProfile >> samplingMilliseconds: anInteger [
	"How long code whose runs are not counted is run again and again under the sampler."

	samplingMilliseconds := anInteger
]

{ #category : 'defaults' }
MCPProfile >> sharePercent [
	"The least share a method, what it calls included, is listed with: under it, a method's share is spread over too many to act on."

	^ 5
]

{ #category : 'private' }
MCPProfile >> sharesBelow: aFrame on: aPath [
	"Each method's samples below aFrame, what it calls included, in the order the methods are met, callers first. A block's are its method's, and a method already on the path, aPath holding the methods above, is not counted again: a recursion holds what its outermost frame holds, and a method aPath starts with holds nothing."

	| totals |
	totals := OrderedDictionary new.
	aFrame receivers do: [ :each | self addSharesOf: each on: aPath to: totals ].
	^ totals
]

{ #category : 'private' }
MCPProfile >> spineFrom: aFrame [
	"The frames from aFrame down that each pass nearly all their caller's samples on, the deepest last: a test's SUnit frames, a tool's dispatch, whose methods hold each sample below them and say nothing of where the time goes. Nearly, so that a sample taken between two runs, or a setUp that takes little, does not stop them at the top."

	| spine |
	spine := OrderedCollection with: aFrame.
	[
		spine last receivers
			detect: [ :each | each tally * 100 >= (spine last tally * self spinePercent) ]
			ifFound: [ :each | spine add: each ]
			ifNone: [ ^ spine ] ] repeat
]

{ #category : 'defaults' }
MCPProfile >> spinePercent [
	"How much of its caller's samples a frame passes on for its method to say nothing of where they go."

	^ 95
]

{ #category : 'accessing' }
MCPProfile >> through [
	"The method of the deepest frame of those that pass nearly all their caller's samples on, below the code, or nil."

	^ through
]

{ #category : 'accessing' }
MCPProfile >> throughCaller [
	"The method of the nearest caller of through that did not come with the image, when through did, or nil. It passes nearly all its caller's samples on too, so methods leaves it out."

	^ throughCaller
]

{ #category : 'accessing' }
MCPProfile >> throughShare [
	"The share of the samples, in percent, that went through the frame of through."

	^ throughShare
]
