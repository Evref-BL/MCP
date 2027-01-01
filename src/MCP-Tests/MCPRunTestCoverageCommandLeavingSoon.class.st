"
A coverage command that soon answers without a test it cannot stop, and tells when the process it left behind has ended its run.
"
Class {
	#name : 'MCPRunTestCoverageCommandLeavingSoon',
	#superclass : 'MCPRunTestCoverageCommand',
	#instVars : [
		'ended'
	],
	#category : 'MCP-Tests-Support',
	#package : 'MCP-Tests',
	#tag : 'Support'
}

{ #category : 'initialization' }
MCPRunTestCoverageCommandLeavingSoon >> initialize [

	super initialize.
	ended := Semaphore new
]

{ #category : 'private - held' }
MCPRunTestCoverageCommandLeavingSoon >> libraryCallTimeLimit [

	^ 100 milliSeconds
]

{ #category : 'private' }
MCPRunTestCoverageCommandLeavingSoon >> runSelectionsUntil: deadline [

	^ [ super runSelectionsUntil: deadline ] ensure: [ ended signal ]
]

{ #category : 'waiting' }
MCPRunTestCoverageCommandLeavingSoon >> waitForTheEndOfItsRun [
	"Answer whether the run ended soon."

	^ (ended waitTimeoutSeconds: 5) not
]
