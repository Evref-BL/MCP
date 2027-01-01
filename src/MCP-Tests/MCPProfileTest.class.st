"
Tests MCPProfile: how it reads a sampling tree, on trees built by hand, and that it profiles a workload where its time goes.
"
Class {
	#name : 'MCPProfileTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Commands',
	#package : 'MCP-Tests',
	#tag : 'Commands'
}

{ #category : 'private' }
MCPProfileTest >> entry [
	"The block that stands for the code profiled."

	^ [ nil ] method
]

{ #category : 'private' }
MCPProfileTest >> profileOf: aTally [

	^ MCPProfile new
		  runs: 10 milliseconds: 200 gcMilliseconds: 10;
		  allocatedBytes: 1258291;
		  read: aTally entry: self entry;
		  yourself
]

{ #category : 'private' }
MCPProfileTest >> shares: someShares [
	"Each method's share, as Class>>selector -> percent, in the order the profile ranks them."

	^ someShares collect: [ :each | each key printString -> each value ] as: Array
]

{ #category : 'tests' }
MCPProfileTest >> testABlockCountsAsItsMethod [
	"A block runs in a frame of its own, and its time is its method's: once, when the method's own frame is on the same path."

	| profile |
	profile := self profileOf: (self treeHolding: 100 code: [ :code |
				            | run |
				            run := code calls: MCPProfileTestTarget >> #run tally: 100.
				            (((run calls: MCPProfileTestTarget >> #slow tally: 70) calls: Collection >> #inject:into: tally: 70)
					             calls: ((MCPProfileTestTarget >> #slow) literals detect: [ :each | each isCompiledBlock ])
					             tally: 70) calls: MCPProfileTestTarget >> #spin: tally: 70.
				            (run calls: MCPProfileTestTarget >> #fast tally: 30) calls: MCPProfileTestTarget >> #spin: tally: 30 ]).
	self assert: (self shares: profile methods) equals: {
			('MCPProfileTestTarget>>#spin:' -> 100).
			('MCPProfileTestTarget>>#slow' -> 70).
			('Collection>>#inject:into:' -> 70).
			('MCPProfileTestTarget>>#fast' -> 30) }.
	self assert: (self shares: profile ownTimes) equals: { ('MCPProfileTestTarget>>#spin:' -> 100) }
]

{ #category : 'tests' }
MCPProfileTest >> testAMethodCountsOnceOnEachPath [
	"A method that calls itself holds what its outermost frame holds, not that plus its inner frames again, which would be more samples than were taken."

	| profile |
	profile := self profileOf: (self treeHolding: 100 code: [ :code |
				            | run |
				            run := code calls: MCPProfileTestTarget >> #run tally: 100.
				            (run calls: MCPProfileTestTarget >> #spin: tally: 60) calls: MCPProfileTestTarget >> #spin: tally: 40.
				            (run calls: MCPProfileTestTarget >> #fast tally: 40) calls: MCPProfileTestTarget >> #spin: tally: 40 ]).
	self assert: (self shares: profile methods) equals: {
			('MCPProfileTestTarget>>#spin:' -> 100).
			('MCPProfileTestTarget>>#fast' -> 40) }
]

{ #category : 'tests' }
MCPProfileTest >> testCodeThatWaitsIsSaidToWait [
	"A sample shows where the code computes, never where it waits."

	| profile |
	profile := MCPProfile new
		           runs: 1 milliseconds: 2000 gcMilliseconds: 0;
		           read: (self treeHolding: 600 code: [ :code | code calls: MCPProfileTestTarget >> #run tally: 600 ])
		           entry: self entry;
		           yourself.
	self assert: (profile printString lines includes:
			 'Warning: The code computed for about 600 of the 2000 ms it took, and waited the rest, which no sample shows.')
]

{ #category : 'tests' }
MCPProfileTest >> testFewSamplesAreSaidToBeFew [
	"A share of a few samples is not a measurement."

	| profile |
	profile := self profileOf: (self treeHolding: 100 code: [ :code | code calls: MCPProfileTestTarget >> #run tally: 100 ]).
	self assert:
		(profile printString lines includes: 'Warning: Only 100 samples, too few for shares to rank methods: run the code more times.')
]

{ #category : 'tests' }
MCPProfileTest >> testNoFrameBelowTheCodeHoldsEverySample [

	| profile |
	profile := self profileOf: (self treeHolding: 100 code: [ :code |
				            code calls: MCPProfileTestTarget >> #slow tally: 70.
				            code calls: MCPProfileTestTarget >> #fast tally: 30 ]).
	self assert: profile through isNil.
	self assert: (self shares: profile methods) equals: {
			('MCPProfileTestTarget>>#slow' -> 70).
			('MCPProfileTestTarget>>#fast' -> 30) }
]

{ #category : 'tests' }
MCPProfileTest >> testOtherProcessesAreLeftOut [
	"MessageTally samples whatever process the sampler interrupted, and roots those not spied on beside the code, with no process. Shares are of the code's samples alone."

	| profile root |
	root := self
		        treeHolding: 100
		        code: [ :code | (code calls: MCPProfileTestTarget >> #run tally: 100) calls: MCPProfileTestTarget >> #fast tally: 40 ].
	(root calls: Delay >> #wait tally: 50) process: nil.
	profile := self profileOf: root.
	self assert: profile samples equals: 100.
	self assert: (self shares: profile methods) equals: { ('MCPProfileTestTarget>>#fast' -> 40) }.
	self deny: (profile methods anySatisfy: [ :each | each key = (Delay >> #wait) ])
]

{ #category : 'tests' }
MCPProfileTest >> testPrintsAsProfileRunAnswers [

	| profile |
	profile := self profileOf: (self treeHolding: 1000 code: [ :code |
				            | run |
				            run := code calls: MCPProfileTestTarget >> #run tally: 1000.
				            run calls: MCPProfileTestTarget >> #slow tally: 700.
				            (run calls: MCPProfileTestTarget class >> #runOnce tally: 300) calls: MCPProfileTestTarget >> #fast tally: 250 ]).
	self
		assert: profile printString lines
		equals:
			#( '1000 samples over 10 runs, 20.0 ms a run, 5% in GC. The second run, unsampled, allocated 1.20 MB. Every sample went through MCPProfileTestTarget>>run.'
			   'Each method''s share of the samples, with what it calls:' '  70% MCPProfileTestTarget>>slow'
			   '  30% MCPProfileTestTarget class>>runOnce' '  25% MCPProfileTestTarget>>fast' 'Each method''s own share:'
			   '  70% MCPProfileTestTarget>>slow' '  25% MCPProfileTestTarget>>fast' '  5% MCPProfileTestTarget class>>runOnce' )
]

{ #category : 'tests' }
MCPProfileTest >> testProfilesWhereTheTimeOfTheCodeGoes [
	"The workload spins three units in slow for one in fast, both in spin:. Sampling varies, so the shares are read with a margin."

	| profile shares |
	profile := MCPProfile of: [ MCPProfileTestTarget new run ] runs: 20.
	self assert: profile runs equals: 20.
	self assert: profile samples > 50.
	self assert: profile through equals: MCPProfileTestTarget >> #run.
	shares := profile methods asDictionary.
	self assert: ((shares at: MCPProfileTestTarget >> #slow) between: 55 and: 95).
	self assert: ((shares at: MCPProfileTestTarget >> #fast) between: 5 and: 45).
	self assert: profile ownTimes first key equals: MCPProfileTestTarget >> #spin:
]

{ #category : 'tests' }
MCPProfileTest >> testRunsGivenCountNoBytes [
	"Every run is sampled, and a sampled run's bytes would be mostly the sampler's."

	self assert: (MCPProfile of: [ Array new: 1000 ] runs: 1) allocatedBytes isNil
]

{ #category : 'tests' }
MCPProfileTest >> testRunsGivenRunTheCodeThatOften [
	"All of them sampled, and no other: code that must not run twice runs once."

	| count profile |
	count := 0.
	profile := MCPProfile of: [ count := count + 1 ] runs: 3.
	self assert: count equals: 3.
	self assert: profile runs equals: 3
]

{ #category : 'tests' }
MCPProfileTest >> testRunsLeftOutCountTheBytesOfAWarmRun [
	"What only a first run does, such as filling a cache, is not what a run allocates: the bytes are counted on the second run."

	| cache profile |
	profile := MCPProfile new
		           samplingMilliseconds: 50;
		           profile: [ cache ifNil: [ cache := Array new: 100000 ] ];
		           yourself.
	self assert: profile allocatedBytes < (Array new: 100000) sizeInMemory
]

{ #category : 'tests' }
MCPProfileTest >> testRunsLeftOutCountTheBytesTheUnsampledRunAllocates [
	"The sampler allocates as it walks the stacks it samples, so the bytes are counted on the run it does not sample."

	| profile |
	profile := MCPProfile new
		           samplingMilliseconds: 50;
		           profile: [ Array new: 1000 ];
		           yourself.
	self assert: (profile allocatedBytes between: (Array new: 1000) sizeInMemory and: 2 * (Array new: 1000) sizeInMemory)
]

{ #category : 'tests' }
MCPProfileTest >> testRunsLeftOutWarmUpThenSampleForAWhile [
	"Twice unsampled, so the JIT is warm and a warm run's bytes are counted, then as often as fits in the time sampled."

	| count profile |
	count := 0.
	profile := MCPProfile new
		           samplingMilliseconds: 50;
		           profile: [
				           count := count + 1.
				           MCPProfileTestTarget new fast ];
		           yourself.
	self assert: profile runs > 1.
	self assert: count equals: profile runs + 2.
	self assert: profile milliseconds >= 50
]

{ #category : 'tests' }
MCPProfileTest >> testSharesAreListedDownToTheirCutoffs [
	"A method holding 5% of the samples, what it calls included, is listed, one holding 4% is not; a method the samples were in themselves is listed from 2%."

	| profile |
	profile := self profileOf: (self treeHolding: 100 code: [ :code |
				            (code calls: MCPProfileTestTarget >> #slow tally: 91) calls: MCPProfileTestTarget >> #spin: tally: 90.
				            (code calls: MCPProfileTestTarget >> #fast tally: 5) calls: MCPProfileTestTarget >> #spin: tally: 3.
				            code calls: MCPProfileTestTarget >> #unit tally: 4 ]).
	self assert: (self shares: profile methods) equals: {
			('MCPProfileTestTarget>>#spin:' -> 93).
			('MCPProfileTestTarget>>#slow' -> 91).
			('MCPProfileTestTarget>>#fast' -> 5) }.
	self assert: (self shares: profile ownTimes) equals: {
			('MCPProfileTestTarget>>#spin:' -> 93).
			('MCPProfileTestTarget>>#unit' -> 4).
			('MCPProfileTestTarget>>#fast' -> 2) }
]

{ #category : 'tests' }
MCPProfileTest >> testThroughALoopOfTheCodeItselfNamesNoCaller [
	"The code gives a block to a method, and the block holds the loop. That method called the block, but the loop is not its own."

	| profile |
	profile := self profileOf: (self treeHolding: 1000 code: [ :code |
				            | do |
				            do := ((code calls: MCPProfileTestTarget >> #run tally: 1000) calls: self entry tally: 1000)
					                  calls: OrderedCollection >> #do:
					                  tally: 1000.
				            do calls: MCPProfileTestTarget >> #slow tally: 700.
				            do calls: MCPProfileTestTarget >> #fast tally: 300 ]).
	self assert: profile through equals: OrderedCollection >> #do:.
	self assert: profile throughCaller isNil
]

{ #category : 'tests' }
MCPProfileTest >> testThroughAMethodOfPharoNamesTheCallerThatIsNot [
	"A slow loop passes every sample on to a method of Pharo, such as do:, which does not say whose loop it is. The method that holds the loop passes them on too, so it is named before the one of Pharo."

	| profile |
	profile := self profileOf: (self treeHolding: 1000 code: [ :code |
				            | do |
				            do := ((((code calls: MCPProfileTestTarget class >> #runOnce tally: 1000)
					                     calls: MCPProfileTestTarget >> #run
					                     tally: 1000) calls: MCPProfileTestTarget >> #slow tally: 1000)
					                   calls: Collection >> #inject:into:
					                   tally: 1000) calls: OrderedCollection >> #do: tally: 1000.
				            do calls: ((MCPProfileTestTarget >> #slow) literals detect: [ :each | each isCompiledBlock ]) tally: 900 ]).
	self assert: profile through equals: OrderedCollection >> #do:.
	self assert: profile throughCaller equals: MCPProfileTestTarget >> #slow.
	self assert:
		(profile printString lines first endsWith: ' Every sample went through MCPProfileTestTarget>>slow, then OrderedCollection>>do:.').
	self assert: ((MCPToolRunProfile new dataFor: profile) at: #throughCaller) equals: 'MCPProfileTestTarget>>slow'
]

{ #category : 'tests' }
MCPProfileTest >> testThroughAMethodThatIsNotPharosNamesNoCaller [

	| profile |
	profile := self profileOf: (self treeHolding: 1000 code: [ :code |
				            | run |
				            run := (code calls: MCPProfileTestTarget class >> #runOnce tally: 1000)
					                   calls: MCPProfileTestTarget >> #run
					                   tally: 1000.
				            run calls: MCPProfileTestTarget >> #slow tally: 700.
				            run calls: MCPProfileTestTarget >> #fast tally: 300 ]).
	self assert: profile through equals: MCPProfileTestTarget >> #run.
	self assert: profile throughCaller isNil
]

{ #category : 'tests' }
MCPProfileTest >> testThroughFollowsFramesThatPassNearlyAllTheirCallersSamplesOn [
	"Each frame of a dispatch may lose a few samples to a side call, so the frames are followed as long as each keeps nearly all its caller's, and the share of the deepest says how many went through it. What the side calls hold is still counted."

	| profile |
	profile := self profileOf: (self treeHolding: 100 code: [ :code |
				            | outer inner run |
				            outer := code calls: TestCase >> #run tally: 96.
				            outer calls: MCPProfileTestTarget >> #unit tally: 4.
				            inner := outer calls: TestCase >> #runCase tally: 92.
				            inner calls: MCPProfileTestTarget >> #spin: tally: 4.
				            run := inner calls: MCPProfileTestTarget >> #run tally: 88.
				            run calls: MCPProfileTestTarget >> #slow tally: 46.
				            run calls: MCPProfileTestTarget >> #fast tally: 38.
				            run calls: MCPProfileTestTarget >> #unit tally: 4 ]).
	self assert: profile through equals: MCPProfileTestTarget >> #run.
	self assert: profile throughShare equals: 88.
	self assert: (self shares: profile methods) equals: {
			('MCPProfileTestTarget>>#slow' -> 46).
			('MCPProfileTestTarget>>#fast' -> 38).
			('MCPProfileTestTarget>>#unit' -> 8) }
]

{ #category : 'tests' }
MCPProfileTest >> testThroughIsTheDeepestFrameEverySampleWentThrough [
	"Every sample of a test run goes through SUnit's frames, and those of the test method, before the time splits. Those methods hold every share, so the deepest is named once, with the share it holds, and the others are not listed. A frame that holds nearly every sample counts, so that a sample taken between two runs does not stop it."

	| profile |
	profile := self profileOf: (self treeHolding: 100 code: [ :code |
				            | run |
				            run := (code calls: TestCase >> #run tally: 97) calls: MCPProfileTestTarget >> #run tally: 96.
				            run calls: MCPProfileTestTarget >> #slow tally: 70.
				            run calls: MCPProfileTestTarget >> #fast tally: 24 ]).
	self assert: profile through equals: MCPProfileTestTarget >> #run.
	self assert: profile throughShare equals: 96.
	self assert: (self shares: profile methods) equals: {
			('MCPProfileTestTarget>>#slow' -> 70).
			('MCPProfileTestTarget>>#fast' -> 24) }
]

{ #category : 'tests' }
MCPProfileTest >> testThroughMethodsOfPharoAloneNamesNoCaller [
	"The code profiled is the caller then, and whoever profiles it knows it."

	| profile |
	profile := self profileOf: (self treeHolding: 1000 code: [ :code |
				            | do |
				            do := (code calls: Collection >> #inject:into: tally: 1000) calls: OrderedCollection >> #do: tally: 1000.
				            do calls: MCPProfileTestTarget >> #slow tally: 700.
				            do calls: MCPProfileTestTarget >> #fast tally: 300 ]).
	self assert: profile through equals: OrderedCollection >> #do:.
	self assert: profile throughCaller isNil
]

{ #category : 'tests' }
MCPProfileTest >> testTimeInGCIsNotWaiting [
	"The sampler takes no sample while the VM collects garbage, so only the time outside it says whether the code waited."

	| collecting waiting |
	collecting := MCPProfile new
		              runs: 1 milliseconds: 2000 gcMilliseconds: 1500;
		              read: (self treeHolding: 600 code: [ :code | code calls: MCPProfileTestTarget >> #run tally: 600 ])
		              entry: self entry;
		              yourself.
	self deny: (collecting printString includesSubstring: 'waited').
	waiting := MCPProfile new
		           runs: 1 milliseconds: 2000 gcMilliseconds: 500;
		           read: (self treeHolding: 600 code: [ :code | code calls: MCPProfileTestTarget >> #run tally: 600 ])
		           entry: self entry;
		           yourself.
	self assert: (waiting printString lines includes:
			 'Warning: The code computed for about 600 of the 1500 ms it took outside GC, and waited the rest, which no sample shows.')
]

{ #category : 'private' }
MCPProfileTest >> treeHolding: aNumber code: aBlock [
	"A root as MessageTally makes one, at the block it spied on, holding the frame of the code, which aBlock gets to grow."

	| root |
	root := MCPProfileTestNode method: self class >> #treeHolding:code: tally: aNumber process: Processor activeProcess.
	aBlock value: (root calls: self entry tally: aNumber).
	^ root
]
