"
Test-only save tool that counts its saves instead of saving the image, or fails as a save that could not write the file does, so that the save tool's answers are tested without writing the image under test.
"
Class {
	#name : 'MCPSaveRecordingTestTool',
	#superclass : 'MCPToolSave',
	#instVars : [
		'saves',
		'failure'
	],
	#category : 'MCP-Tests-Resources-Catalog',
	#package : 'MCP-Tests-Resources',
	#tag : 'Catalog'
}

{ #category : 'metadata' }
MCPSaveRecordingTestTool class >> shouldAutoRegister [
	"A fixture is not a tool anyone asked for, and an image that loads MCP's tests serves MCP too, so every fixture says so itself rather than relying on the package it sits in."

	^ false
]

{ #category : 'metadata' }
MCPSaveRecordingTestTool class >> toolName [
	"Its own name, so that no server ever answers a call to save with it, nor a call to it with a real save."

	^ 'save_recording_test_tool'
]

{ #category : 'initialization' }
MCPSaveRecordingTestTool >> failWith: anError [
	"Fail every save with anError, as one that did not write the file does."

	failure := anError
]

{ #category : 'initialization' }
MCPSaveRecordingTestTool >> initialize [

	super initialize.
	saves := 0
]

{ #category : 'accessing' }
MCPSaveRecordingTestTool >> saves [

	^ saves
]

{ #category : 'private - saving' }
MCPSaveRecordingTestTool >> snapshot [

	failure ifNotNil: [ :error | ^ error ].
	saves := saves + 1.
	^ nil
]
