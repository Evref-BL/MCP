"
Runs profile_run's code as evaluate runs code, with its process, limits, stops and Transcript, but compiles it first and profiles the doIt it compiled to, so that neither the compilation nor the printing of the value is sampled. Its value is the profile.
"
Class {
	#name : 'MCPProfileEvaluation',
	#superclass : 'MCPEvaluateCommand',
	#instVars : [
		'runs',
		'samplingMilliseconds'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'accessing' }
MCPProfileEvaluation class >> processName [
	"What the process the code runs in is called: the tool's name, which a person listing processes recognises."

	^ 'profile_run'
]

{ #category : 'accessing' }
MCPProfileEvaluation >> runs [
	"How many times the code was asked to run, or nil."

	^ runs
]

{ #category : 'initialization' }
MCPProfileEvaluation >> runs: anInteger [
	"Run the code anInteger times, every run sampled, or, when it is nil, twice to warm up, then again and again for a while."

	runs := anInteger
]

{ #category : 'initialization' }
MCPProfileEvaluation >> samplingMilliseconds: anInteger [
	"How long code whose runs are not counted is run again and again, when not the profile's own default."

	samplingMilliseconds := anInteger
]

{ #category : 'executing' }
MCPProfileEvaluation >> valueFailingWith: failBlock [
	"Compile the code as evaluate compiles it, a syntax error going to failBlock, then profile the doIt it compiled to, run alone: neither its compilation nor the printing of its value. Answer the profile."

	| doIt profile |
	doIt := self doItCompiler
		        requestor: (MCPPlaygroundRequestor forCode: code);
		        failBlock: failBlock;
		        source: code;
		        compile.
	doIt ifNil: [ ^ nil ].
	profile := MCPProfile new.
	samplingMilliseconds ifNotNil: [ :duration | profile samplingMilliseconds: duration ].
	profile profile: [ nil withArgs: #(  ) executeMethod: doIt ] entry: doIt runs: runs.
	^ profile
]
