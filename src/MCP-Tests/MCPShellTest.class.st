"
Tests the quoting of MCPShell and MCPWindowsShell, which any system can check, and what the shell of this system answers.
"
Class {
	#name : 'MCPShellTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'tests' }
MCPShellTest >> testACommandThatDoesNotExistFails [

	| result |
	result := MCPShell current resultOf: 'mcp-no-such-command'.
	self deny: (result at: #status) equals: 0.
	self denyEmpty: (result at: #output)
]

{ #category : 'tests' }
MCPShellTest >> testAFailureKeepsItsStatusAndWhatTheCommandSaid [

	| result |
	result := MCPShell current resultOf: 'git -C no/such/directory status'.
	self assert: (result at: #status) equals: 128.
	self assert: ((result at: #output) includesSubstring: 'no/such/directory')
]

{ #category : 'tests' }
MCPShellTest >> testAnArgumentReachesTheProgramAsItIs [
	"Git keeps the value in a file and gives it back, so what it answers is what it was given."

	| file git shell |
	shell := MCPShell current.
	file := FileLocator temp asFileReference / ('mcp shell l''été ' , UUID new asString).
	git := 'git config --file ' , (shell quote: file pathString).
	[
		#( 'plain' 'two words' 'l''été' 'a "quoted" word' 'ends with \' '\"' '100% of %PATH%' '^ & | < > ( ) ! $HOME `x` *'
		   '€' ) do: [ :each |
				| result |
				result := shell resultOf: (String streamContents: [ :stream | stream << git << ' mcp.value ' << (shell quote: each) ]).
				self assert: (result at: #status) equals: 0.
				result := shell resultOf: git , ' --get mcp.value'.
				self assert: (result at: #output) trimRight equals: each ] ] ensure: [ file ensureDelete ]
]

{ #category : 'tests' }
MCPShellTest >> testQuoteForAPosixShell [

	self assert: (MCPShell new quote: 'two words') equals: '''two words'''.
	self assert: (MCPShell new quote: 'l''été') equals: '''l''"''"''été'''.
	self assert: (MCPShell new quote: (String crlf join: #( 'one' 'two' ))) equals: (String lf join: #( '''one' 'two''' ))
]

{ #category : 'tests' }
MCPShellTest >> testQuoteForWindows [
	"The caret is for cmd.exe, the double quotes and the backslashes for the program."

	self assert: (MCPWindowsShell new quote: 'two words') equals: '^"two words^"'.
	self assert: (MCPWindowsShell new quote: 'C:\l''été\') equals: '^"C:\l''été\\^"'.
	self assert: (MCPWindowsShell new quote: 'a "b"') equals: '^"a \^"b\^"^"'.
	self assert: (MCPWindowsShell new quote: '%PATH% & x') equals: '^"^%PATH^% ^& x^"'
]
