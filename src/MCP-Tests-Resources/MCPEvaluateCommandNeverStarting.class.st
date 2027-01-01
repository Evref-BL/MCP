"
An evaluate command that keeps its evaluator without starting it, as if other processes had kept the processor until the time limit, whatever the scheduler does with processes of one priority. It looks more often than the command does, so it answers soon after a short limit.
"
Class {
	#name : 'MCPEvaluateCommandNeverStarting',
	#superclass : 'MCPEvaluateCommand',
	#instVars : [
		'evaluator'
	],
	#category : 'MCP-Tests-Resources-Evaluate',
	#package : 'MCP-Tests-Resources',
	#tag : 'Evaluate'
}

{ #category : 'accessing' }
MCPEvaluateCommandNeverStarting >> evaluator [

	^ evaluator
]

{ #category : 'private' }
MCPEvaluateCommandNeverStarting >> start: aProcess [

	evaluator := aProcess
]

{ #category : 'private' }
MCPEvaluateCommandNeverStarting >> watchMilliseconds [

	^ 10
]
