"
A node of a sampling tree as MessageTally answers one, built by hand: the method or block a frame ran, how many samples went through it, the process they were taken in, nil for other processes, and the frames it called.
"
Class {
	#name : 'MCPProfileTestNode',
	#superclass : 'Object',
	#instVars : [
		'method',
		'tally',
		'process',
		'receivers'
	],
	#category : 'MCP-Tests-Resources-Profiling',
	#package : 'MCP-Tests-Resources',
	#tag : 'Profiling'
}

{ #category : 'instance creation' }
MCPProfileTestNode class >> method: aCompiledCode tally: anInteger process: aProcess [

	^ self new method: aCompiledCode tally: anInteger process: aProcess
]

{ #category : 'building' }
MCPProfileTestNode >> calls: aCompiledCode tally: anInteger [
	"Answer the frame this one called, in the same process."

	| node |
	node := self class method: aCompiledCode tally: anInteger process: process.
	receivers := receivers copyWith: node.
	^ node
]

{ #category : 'accessing' }
MCPProfileTestNode >> method [

	^ method
]

{ #category : 'initialization' }
MCPProfileTestNode >> method: aCompiledCode tally: anInteger process: aProcess [

	method := aCompiledCode.
	tally := anInteger.
	process := aProcess.
	receivers := #(  )
]

{ #category : 'accessing' }
MCPProfileTestNode >> process [

	^ process
]

{ #category : 'accessing' }
MCPProfileTestNode >> process: aProcess [
	"Nil for a frame of another process than the code's."

	process := aProcess
]

{ #category : 'accessing' }
MCPProfileTestNode >> receivers [

	^ receivers
]

{ #category : 'accessing' }
MCPProfileTestNode >> tally [

	^ tally
]
