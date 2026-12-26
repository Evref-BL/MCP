"
Says that a Metacello load took a version of an attached checkout's packages other than the one the checkout is at, and left the checkout where it was: the image and the checkout then differ.

I am a warning so that evaluate reports me beside its result. Nobody has to handle me: unhandled, as in a load a forked process runs, I write my text on the Transcript and the load goes on.

	MCPCheckoutLeftInPlace signalFor: aRepository version: 'v1.0.0'
"
Class {
	#name : 'MCPCheckoutLeftInPlace',
	#superclass : 'Warning',
	#instVars : [
		'repository',
		'version'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'signaling' }
MCPCheckoutLeftInPlace class >> signalFor: aRepository version: aString [

	^ self new
		  initializeRepository: aRepository version: aString;
		  signal
]

{ #category : 'handling' }
MCPCheckoutLeftInPlace >> defaultAction [
	"Nobody handled me. The load is right as it is, so it goes on, where a warning's own default would open a debugger, which quits a headless image."

	self traceCr: self description.
	^ nil
]

{ #category : 'initialization' }
MCPCheckoutLeftInPlace >> initializeRepository: aRepository version: aString [

	repository := aRepository.
	version := aString
]

{ #category : 'accessing' }
MCPCheckoutLeftInPlace >> messageText [
	"The same for every package of one load, so that a tool that keeps a warning's text once names the checkout once. A package with changes the image alone holds may be left as it is by the load, so I do not say that all were replaced."

	^ String streamContents: [ :stream |
			  stream << 'The load read ' << version << ' of ' << repository name << ' from Git, and the checkout stays on '
			  << repository head description << ' in ' << repository location fullName << '. The packages it loaded are those of '
			  << version
			  <<
			  ', not of the checkout''s files: an export would write them over the files. Before you work on that project again, load the files with repository_reload: loading its baseline is not enough. The reload drops the changes that only the image holds, so first read the source of those you want to keep, and compile them again after it.' ]
]
