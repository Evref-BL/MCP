"
What the presenters that act on an MCP server share: the buttons that start, stop and refresh it, and the reading of a port typed into a field.
"
Trait {
	#name : 'TMCPServerControls',
	#category : 'MCP-UI-Presenters',
	#package : 'MCP-UI',
	#tag : 'Presenters'
}

{ #category : 'server port' }
TMCPServerControls >> invalidPortText [

	^ 'Enter a port between 0 and 65535, or 0 for a free one.'
]

{ #category : 'server actions' }
TMCPServerControls >> newRefreshButton [

	^ self newButton
		  label: 'Refresh';
		  icon: (self iconNamed: #refreshCircling);
		  yourself
]

{ #category : 'server actions' }
TMCPServerControls >> newStartButton [

	^ self newButton
		  label: 'Start';
		  icon: (self iconNamed: #go);
		  yourself
]

{ #category : 'server actions' }
TMCPServerControls >> newStopButton [

	^ self newButton
		  label: 'Stop';
		  icon: self serverStopIcon;
		  yourself
]

{ #category : 'server port' }
TMCPServerControls >> portFrom: aString [
	"The port a field asks for, or nil when its text is not one. Only digits are read, since asInteger takes the first run of digits wherever it is. 0 asks for a free port."

	| text |
	text := aString asString trimBoth.
	(text isNotEmpty and: [ (text allSatisfy: [ :each | each isDigit ]) and: [ text asInteger <= 65535 ] ]) ifFalse: [ ^ nil ].
	^ text asInteger
]

{ #category : 'server status' }
TMCPServerControls >> serverStopIcon [
	"The icon set has no stop square, only a cross that reads as delete, so it is drawn."

	| form |
	form := Form extent: 16 @ 16 depth: 32.
	form fillColor: Color transparent.
	form getCanvas fillRectangle: (3 @ 3 extent: 10 @ 10) color: (Color r: 0.85 g: 0.25 b: 0.2).
	^ form
]
