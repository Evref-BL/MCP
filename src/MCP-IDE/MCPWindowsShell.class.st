"
Runs a command line in cmd.exe.

An argument is read twice. cmd.exe reads the whole line first, and takes a single quote as an ordinary character. The program then splits its own arguments, by the rules of the C runtime of Windows. So an argument is quoted for the program, and every character cmd.exe gives a meaning to is then escaped for cmd.exe.

The system function of the C library is not used here. It reads the command in the code page of the user, where an accent is another character. It also opens a console window for each command, since an image has none of its own: what is typed at that moment goes to that window, and a Ctrl+C stops the command. So the process is made here, without a window.
"
Class {
	#name : 'MCPWindowsShell',
	#superclass : 'MCPShell',
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'private - windows' }
MCPWindowsShell >> closeHandle: aHandle [

	^ self ffiCall: #( int CloseHandle #( void #* aHandle ) ) module: 'kernel32.dll'
]

{ #category : 'private' }
MCPWindowsShell >> commandLineFor: aCommandString [
	"The two options before /c leave out what the user has cmd.exe run first, and have it take the rest, between the outer double quotes, as it is."

	^ String streamContents: [ :stream |
			  stream << (self quoteForProgram: (OSEnvironment current at: 'COMSPEC' ifAbsent: [ 'cmd.exe' ])) << ' /d /s /c "'
			  << aCommandString << $" ]
]

{ #category : 'private - windows' }
MCPWindowsShell >> createProcess: aCommandLine startup: startupInformation information: processInformation [
	"The flag is CREATE_NO_WINDOW. A null pointer is a size_t of 0, which is as wide: Pharo 9 passes no 0 as a pointer."

	^ self
		  ffiCall:
			  #( int CreateProcessW #( size_t 0 #, Win32WideString aCommandLine #, size_t 0 #, size_t 0 #, int 0 #, uint 16r08000000
			        #, size_t 0 #, size_t 0 #, void #* startupInformation #, void #* processInformation ) )
		  module: 'kernel32.dll'
]

{ #category : 'private - windows' }
MCPWindowsShell >> exitCodeOf: aProcessHandle into: bytes [

	^ self ffiCall: #( int GetExitCodeProcess #( void #* aProcessHandle #, void #* bytes ) ) module: 'kernel32.dll'
]

{ #category : 'quoting' }
MCPWindowsShell >> quote: aString [
	"Between double quotes for the program, where a backslash is doubled only before a double quote. The caret then escapes each character cmd.exe gives a meaning to, the double quotes among them, so that cmd.exe never takes a part of the line as quoted: between quotes it would still replace the name of a variable between percent signs."

	^ String streamContents: [ :stream |
			  (self quoteForProgram: aString) do: [ :each |
					  ('"^&|<>()%!' includes: each) ifTrue: [ stream nextPut: $^ ].
					  stream nextPut: each ] ]
]

{ #category : 'private' }
MCPWindowsShell >> quoteForProgram: aString [

	| backslashes |
	backslashes := 0.
	^ String streamContents: [ :stream |
			  stream nextPut: $".
			  aString do: [ :each |
					  each = $" ifTrue: [ stream next: backslashes + 1 put: $\ ].
					  backslashes := each = $\
						                 ifTrue: [ backslashes + 1 ]
						                 ifFalse: [ 0 ].
					  stream nextPut: each ].
			  stream
				  next: backslashes put: $\;
				  nextPut: $" ]
]

{ #category : 'private' }
MCPWindowsShell >> quotePath: aString [
	"cmd.exe needs the double quotes themselves here. A path holds none."

	^ String streamContents: [ :stream | stream << $" << aString << $" ]
]

{ #category : 'running' }
MCPWindowsShell >> statusOf: aCommandString [
	"Run the command, and answer the status it exits with, or -1 when no process could be made. The two structures are those of processthreadsapi.h: STARTUPINFOW, of which only the size is set, and PROCESS_INFORMATION, which starts with the handles of the process and of its thread."

	| exitCode process processInformation startupInformation thread wordSize |
	wordSize := Smalltalk vm wordSize.
	startupInformation := self zeroedBytes: (wordSize = 8
			                       ifTrue: [ 104 ]
			                       ifFalse: [ 68 ]).
	startupInformation unsignedLongAt: 1 put: startupInformation size bigEndian: false.
	processInformation := self zeroedBytes: 24.
	(self
		 createProcess: (self commandLineFor: aCommandString) asWin32WideString
		 startup: startupInformation
		 information: processInformation) = 0 ifTrue: [ ^ -1 ].
	process := processInformation pointerAt: 1.
	thread := processInformation pointerAt: 1 + wordSize.
	exitCode := self zeroedBytes: 4.
	^ [
		  self waitFor: process.
		  self exitCodeOf: process into: exitCode.
		  exitCode unsignedLongAt: 1 bigEndian: false ] ensure: [
			  self closeHandle: thread.
			  self closeHandle: process ]
]

{ #category : 'private - windows' }
MCPWindowsShell >> waitFor: aProcessHandle [
	"The number is INFINITE."

	^ self ffiCall: #( uint WaitForSingleObject #( void #* aProcessHandle #, uint 16rFFFFFFFF ) ) module: 'kernel32.dll'
]

{ #category : 'private' }
MCPWindowsShell >> zeroedBytes: aSize [

	^ (ByteArray new: aSize)
		  pinInMemory;
		  yourself
]
