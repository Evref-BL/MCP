"
Runs debug_watch's expression as evaluate runs code, with its process, limits, stops, preview and Transcript, but runs the doIt debug_watch compiled before its probes went in, and records what the probes see while that doIt runs alone: neither the evaluation's setup nor the printing of the value.
"
Class {
	#name : 'MCPDebugWatchEvaluation',
	#superclass : 'MCPEvaluateCommand',
	#instVars : [
		'doIt',
		'recorder'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'accessing' }
MCPDebugWatchEvaluation class >> processName [
	"What the process the expression runs in is called: the tool's name, which a person listing processes recognises."

	^ 'debug_watch'
]

{ #category : 'initialization' }
MCPDebugWatchEvaluation >> doIt: aCompiledMethod recorder: aRecorder [
	"Run aCompiledMethod, the code compiled, instead of compiling the code, and record into aRecorder what the probes see while it runs."

	doIt := aCompiledMethod.
	recorder := aRecorder
]

{ #category : 'executing' }
MCPDebugWatchEvaluation >> valueFailingWith: failBlock [
	"Run the doIt compiled before the probes went in, which compiling would run through, and record what the probes see while it runs: not this evaluation's setup, nor the printing of its value, which runs the value's own code."

	^ recorder recordDuring: [ nil withArgs: #(  ) executeMethod: doIt ]
]
