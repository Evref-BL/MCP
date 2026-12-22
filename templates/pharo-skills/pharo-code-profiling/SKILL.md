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
2. Run it with `profile_run`. Left out, `runs` runs the code twice to warm the
   JIT and count what a run allocates, then again and again for about two
   seconds. Give `runs: 1` to code that must not run twice, or that takes
   seconds on its own.
3. Read the profile, as below.
4. Change one thing, profile the same code again, and compare the shares.
   Verify behavior with focused tests.

## Reading The Profile

```
1204 samples over 96 runs, 20.8 ms a run, 3% in GC. The second run, unsampled, allocated 1.20 MB. Every sample went through Parser>>parse:.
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
  on, so the first list leaves their methods out: the time splits below it.
- When that frame runs one of Pharo's own methods, the summary first names the
  nearest caller that did not come with Pharo, yours or a library's: `went
  through Parser>>parse:, then OrderedCollection>>do:`. Read that caller first.
- A method's share counts what it calls, its blocks included, once on each
  path. A method called from many places sums what every call costs, which
  no single frame shows. This list says who is responsible.
- A method's own share is the samples taken in it alone, primitives and
  inlined code included. This list says what is expensive, and is usually what
  to act on.
- A method is named where it is defined: `SequenceableCollection>>do:` may run
  on an `Array`.
- The bytes are what the image allocated during the second run, after what
  only a first run does, and left unsampled because the sampler allocates as
  it samples. Many bytes and a large share in GC are an allocation problem,
  which no method in the lists fixes on its own: allocate less.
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

A profile says how much a run allocates, not where, nor what stays after it.
Pharo has no allocation profiler of its own;
[Illimani](https://github.com/jordanmontt/illimani-memory-profiler) is one, for
Pharo 12 and later, to load in an image made for the question rather than the
one holding the work. For what the code keeps, `SpaceTally` counts each class's
instances before and after, and `ReferenceFinder findPathTo:` answers what
holds an object that should be gone.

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
- Compare the shares of the same code profiled the same way; numbers of
  different code say nothing of each other.

## Report

Report the code profiled, its runs, samples and bytes, the top shares and own
shares, the change made, the before-and-after comparison, and the tests that
showed behavior unchanged.
