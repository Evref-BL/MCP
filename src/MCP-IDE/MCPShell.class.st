"
Runs a command line in the shell of the system, through the C library's system function, and quotes the arguments of that command line.

MCPShell current answers the one for this system. MCPShell itself speaks to a POSIX shell, and MCPWindowsShell to cmd.exe, which reads quotes in another way.

A status of zero says that the command succeeded: its output is then the answer that was asked for, without what the command warned of. Any other says that it failed or did not run: its output then says why, and is never that answer.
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
MCPShell >> redirect: aCommandString to: outputFile errorsTo: errorFile [

	^ String streamContents: [ :stream |
		  stream << aCommandString << ' > ' << (self quotePath: outputFile pathString) << ' 2> '
		  << (self quotePath: errorFile pathString) ]
]

{ #category : 'running' }
MCPShell >> resultOf: aCommandString [
	"Run the command, and answer its status and its output. A command that succeeds may still warn on its error output, which is no part of what was asked for, and is left out; of one that fails, it says why, and follows the output."

	| errorFile outputFile |
	outputFile := self temporaryFile.
	errorFile := self temporaryFile.
	^ [
		  | output status |
		  status := self statusOf: (self redirect: aCommandString to: outputFile errorsTo: errorFile).
		  output := self textOf: outputFile.
		  status = 0 ifFalse: [ output := output , (self textOf: errorFile) ].
		  {
			  (#status -> status).
			  (#output -> output) } asDictionary ] ensure: [
			  self
				  discard: outputFile;
				  discard: errorFile ]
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
MCPShell >> temporaryFile [

	^ FileLocator temp asFileReference
	  / (String streamContents: [ :stream | stream << 'mcp-command-' << UUID new asString << '.log' ])
]

{ #category : 'private' }
MCPShell >> textFrom: bytes [
	"Git writes UTF-8. The shell itself may not, when it says in the user's language that it cannot run a command."

	^ [ bytes utf8Decoded ]
		  on: ZnCharacterEncodingError
		  do: [ bytes asString ]
]

{ #category : 'private' }
MCPShell >> textOf: aFileReference [
	"Nothing when the command did not get as far as making the file."

	aFileReference exists ifFalse: [ ^ '' ].
	^ self textFrom: (aFileReference binaryReadStreamDo: [ :stream | stream upToEnd ])
]
