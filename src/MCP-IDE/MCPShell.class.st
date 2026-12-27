"
Runs a command line in the shell of the system, through the C library's system function, and quotes the arguments of that command line.

MCPShell current answers the one for this system. MCPShell itself speaks to a POSIX shell, and MCPWindowsShell to cmd.exe, which reads quotes in another way.

A status of zero says that the command succeeded. Any other says that it failed or did not run: its output then says why, and is never the answer that was asked for.
"
Class {
	#name : 'MCPShell',
	#superclass : 'Object',
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPShell class >> current [
	"The shell of the system the image runs on."

	^ (OSPlatform current isWindows
		   ifTrue: [ MCPWindowsShell ]
		   ifFalse: [ MCPShell ]) new
]

{ #category : 'private' }
MCPShell >> discard: aFileReference [
	"Windows does not delete a file that a process still holds, such as the maintenance git leaves running behind a commit. The answer is known by then, so the file stays in the temporary directory."

	[ aFileReference ensureDelete ]
		on: Error
		do: [ :error | error return ]
]

{ #category : 'quoting' }
MCPShell >> quote: aString [
	"The string as one argument of a command. A newline in it is a line feed, as programs expect."

	^ String streamContents: [ :stream |
			  stream nextPut: $'.
			  aString withUnixLineEndings do: [ :each |
					  each = $'
						  ifTrue: [ stream nextPutAll: '''"''"''' ]
						  ifFalse: [ stream nextPut: each ] ].
			  stream nextPut: $' ]
]

{ #category : 'private' }
MCPShell >> quotePath: aString [
	"The path of a file the shell itself opens, not the program it runs."

	^ self quote: aString
]

{ #category : 'private' }
MCPShell >> redirect: aCommandString to: aFileReference [

	^ String streamContents: [ :stream | stream << aCommandString << ' > ' << (self quotePath: aFileReference pathString) << ' 2>&1' ]
]

{ #category : 'running' }
MCPShell >> resultOf: aCommandString [
	"Run the command, and answer its status and what it wrote on its two outputs."

	| outputFile |
	outputFile := FileLocator temp asFileReference
	              / (String streamContents: [ :stream | stream << 'mcp-command-' << UUID new asString << '.log' ]).
	^ [
		  | status |
		  status := self statusOf: (self redirect: aCommandString to: outputFile).
		  {
			  (#status -> status).
			  (#output -> (outputFile exists
				    ifTrue: [ self textFrom: (outputFile binaryReadStreamDo: [ :stream | stream upToEnd ]) ]
				    ifFalse: [ '' ])) } asDictionary ] ensure: [ self discard: outputFile ]
]

{ #category : 'running' }
MCPShell >> statusOf: aCommandString [
	"Run the command, and answer the status it exits with: zero when it succeeded. The C library answers that status in the second byte, and a signal that stopped the command in the first."

	| status |
	status := self system: aCommandString.
	^ status > 255
		  ifTrue: [ status bitShift: -8 ]
		  ifFalse: [ status ]
]

{ #category : 'private' }
MCPShell >> system: aCommandString [

	^ LibC uniqueInstance system: aCommandString
]

{ #category : 'private' }
MCPShell >> textFrom: bytes [
	"Git writes UTF-8. The shell itself may not, when it says in the user's language that it cannot run a command."

	^ [ bytes utf8Decoded ]
		  on: ZnCharacterEncodingError
		  do: [ bytes asString ]
]
