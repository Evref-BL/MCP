---
name: pharo-code-profiling
description: Profile running Pharo code to find where its time or its memory goes, and read what the profile answers. Use for slow code, code that allocates much or keeps memory, before-and-after comparisons, and whenever a single `#timeToRun` number would not say why.
---

# Pharo Code Profiling

## Model

`#timeToRun` answers how long, never why, and one run is noisy: JIT warm-up, GC
and scheduling all move it. A sampling profiler interrupts the code every
millisecond and records its stack, so what it answers is a distribution. Trust
the ranking and the proportions, not the individual numbers.

## Workflow

1. Write code that is the question: the operation that is slow, on data of
   the size that makes it slow, and nothing around it that the question is not
   about.
2. Run it with `profile_run`. Left out, `runs` runs the code once to warm the
   JIT, then again and again for about two seconds. Give `runs: 1` to code
   that must not run twice, or that takes seconds on its own.
3. Read the profile, as below.
4. Change one thing, profile the same code again, and compare the shares.
   Verify behavior with focused tests.

## Reading The Profile

```
1204 samples over 96 runs, 20.8 ms a run, 3% in GC. Every sample went through Parser>>parse:.
Each method's share of the samples, with what it calls:
  71% Parser>>parseStatement
  48% Scanner>>next
  22% Dictionary>>at:ifAbsent:
Each method's own share:
  31% Scanner>>next
  18% Dictionary>>at:ifAbsent:
```

- The frame the summary names is the deepest of those the samples went
  through on their way, such as a test's SUnit frames or a tool's dispatch,
  with the share that did. It and the frames above it pass nearly every sample
  on, so the lists leave their methods out: the time splits below it.
- A method's share counts what it calls, its blocks included, once on each
  path. A method called from many places sums what every call costs, which
  no single frame shows. This list says who is responsible.
- A method's own share is the samples taken in it alone, primitives and
  inlined code included. This list says what is expensive, and is usually what
  to act on.
- A method is named where it is defined: `SequenceableCollection>>do:` may run
  on an `Array`.
- A large share in GC is an allocation problem, which no method in the lists
  fixes on its own: allocate less.
- A warning says when there are too few samples for shares to rank methods, or
  when the code waited rather than computed, which no sample shows.

## Longer Work

When `profile_run` stops code at its time limit, its answer gives the fork that
profiles it without one and writes the profile to a file. `MCPProfile of: [
... ]` and `MCPProfile of: [ ... ] runs: 1` profile from any code, and print as
`profile_run` answers.

## The Whole Tree

When the question is which path to a method costs, rather than what it costs
over all, read `MessageTally`'s tree:

```smalltalk
| tally |
tally := MessageTally
	         spyOn: [ "..." ]
	         reportOtherProcesses: false
	         cutoff: 2
	         openResultWindow: false
	         closeAfter: false.
String streamContents: [ :stream | tally report: stream cutoff: 2 ]
```

A percentage there is of the whole block and includes everything below it;
`primitives` is its parent's own time. The cutoff decides what
`report:cutoff:` prints. A node of fewer than about 25 samples is noise: run
longer rather than lower the cutoff.

## Whole-Image Profiling

Use it when the work happens in another process, or when the question is about
the image rather than one block. `AndreasSystemProfiler` is driven by the VM: it
samples every process, including those above the priority at which a Smalltalk
sampler is starved, and names the primitive the VM is running.

```smalltalk
| profiler |
profiler := AndreasSystemProfiler new.
profiler spyOn: [ "..." ].
String streamContents: [ :stream | profiler report: stream cutoff: 2 ]
```

Send `spyOn:` to an instance, as above: sent to the class, it ends in
`doReport`, which opens a window. Its tree is rooted at the image, so a report
taken through a tool call opens with the frames of the server handling it; read
from the workload's entry method down.

## Memory

A profile counts time, and says of memory only the share spent in GC. When
that share is large, or the image grows, the question is one of two: what the
code allocates, which the GC then spends time collecting, or what it keeps.

The VM counts every byte it allocates, which says how much first:

```smalltalk
| start |
start := Smalltalk vm parameterAt: 34.
"..."
((Smalltalk vm parameterAt: 34) - start) humanReadableByteSizeString
```

### Where It Allocates

Pharo has no allocation profiler of its own. Illimani is one, for Pharo 12 and
later: it wraps the methods that allocate, and records a sample of the objects
they make with the stack that made each. Load it in an image made for the
question rather than the one holding the work: it brings MethodProxies,
NeoJSON and NeoCSV, and wraps the allocators of every process while it runs.

```smalltalk
EpMonitor disableDuring: [
	Metacello new
		baseline: 'IllimaniProfiler';
		repository: 'github://jordanmontt/illimani-memory-profiler:main/src';
		load ]
```

Count the samples by the first method of the package the question is about,
which is where a change goes:

```smalltalk
| profiler counts |
profiler := FiLiP new.
profiler profileOn: [ "..." ].
counts := Bag new.
profiler objectAllocations do: [ :each |
	each sendersCallStack asMethodWithOffsetCollection
		detect: [ :frame | frame method method package name = 'MyPackage' ]
		ifFound: [ :frame | counts add: frame method method name ] ].
counts sortedCounts first: (10 min: counts asSet size)
```

- It records 1 allocation in 100 by default, and runs the code a few times
  slower; its shares match those of every allocation. `samplingRate: 1`
  records each one, many times slower. Read the counts as shares.
- `profiler queryAllocationStats` groups the same samples by class, in
  `allocationsByAllocatedObject`, and by the method that sent the allocation,
  in `allocationsByAllocationSite`. A collection's own methods are the site of
  every collection grown anywhere, so the package's first frame says more.
- It sees what the allocating methods make: `basicNew`, `new:`, copies, `@`.
  The VM makes blocks that capture variables, `{ }` arrays and large integers
  itself, unseen. When `queryAllocationStats totalAllocatedMemory`, times the
  sampling's 100, is far below the VM's count, look for blocks the loop
  creates.
- Lifetimes, in `allocationsByLifetime`, count the bytes allocated meanwhile,
  the profiler's own included, and end at the stop: compare them within one
  profile only.

### What It Keeps

Count every class's instances before and after, each after a full GC, and
read the classes that grew:

```smalltalk
| census before after |
census := [
	Smalltalk garbageCollect.
	SpaceTally new systemWideSpaceTally
		inject: Dictionary new
		into: [ :counts :item | counts at: item analyzedClassName put: item instanceCount; yourself ] ].
before := census value.
"..."
after := census value.
((after associations collect: [ :each | each key -> (each value - (before at: each key ifAbsent: [ 0 ])) ])
	sorted: [ :a :b | a value >= b value ]) first: 10
```

Run the operation without keeping what it answers, or the census counts that
too. Other processes allocate meanwhile, so a class grown by a few instances
says little; run the operation many times and read the classes grown in
proportion.

Then ask what holds one of them. After `Smalltalk garbageCollect`, so that
`allInstances` answers only live objects, `ReferenceFinder findPathTo: (MyClass
allInstances last)` answers the chain of objects from `Smalltalk` to it, or nil
when nothing keeps it; collect each one's `class name` to read it. The first
link that should not hold the next is the leak.

## Measuring Instead Of Profiling

A profile ranks, it does not measure. For a before-and-after number:

```smalltalk
"one run, as a Duration"
[ "..." ] timeToRun

"iterations per second over five seconds, which absorbs the noise"
[ "..." ] bench
```

Time the same thing at least three times and report the minimum rather than the
mean: the minimum is the run least disturbed by GC and scheduling.

## Stop Before

- One sampler runs at a time: `profile_run` and `MessageTally` answer "it
  seems a tally is already running" while another profile runs. Let a forked
  profile end first, and before the image is saved.
- `FiLiP new` takes a gigabyte until it is collected: keep what it counted,
  not the profiler, and never save an image that holds one.
- Compare the shares of the same code profiled the same way; numbers of
  different code say nothing of each other.

## Report

Report the code profiled, its runs and samples, the top shares and own shares,
or for memory the bytes allocated, the methods or classes found and the
sampling rate, then the change made, the before-and-after comparison, and the
tests that showed behavior unchanged.
