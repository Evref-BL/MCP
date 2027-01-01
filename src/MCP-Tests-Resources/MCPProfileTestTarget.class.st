"
A workload for profile tests whose time splits three to one: slow spins three units through a block, fast one unit, and both spin in spin:, a method two callers share.
"
Class {
	#name : 'MCPProfileTestTarget',
	#superclass : 'Object',
	#category : 'MCP-Tests-Resources-Profiling',
	#package : 'MCP-Tests-Resources',
	#tag : 'Profiling'
}

{ #category : 'running' }
MCPProfileTestTarget class >> runOnce [

	^ self new run
]

{ #category : 'running' }
MCPProfileTestTarget >> fast [

	^ self spin: self unit
]

{ #category : 'running' }
MCPProfileTestTarget >> run [
	"Three units of spinning in slow for one in fast."

	^ self slow + self fast
]

{ #category : 'running' }
MCPProfileTestTarget >> slow [
	"Its spinning runs in a block, which a profile counts as this method's."

	^ #( 1 2 3 ) inject: 0 into: [ :sum :each | sum + (self spin: self unit) ]
]

{ #category : 'running' }
MCPProfileTestTarget >> spin: anInteger [

	| total |
	total := 0.
	1 to: anInteger do: [ :each | total := total + (each \\ 7) ].
	^ total
]

{ #category : 'running' }
MCPProfileTestTarget >> unit [
	"Spinning some ten milliseconds on a laptop, so that a run spans several samples even on Windows, whose clock ticks every sixteen: a run as short as the time between two samples would be sampled at much the same point of each run."

	^ 4000000
]
