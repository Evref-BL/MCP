"
Fixture whose suite makes seven cases of one test method, each with a number of its own, as a class that reads its cases from a file does. The seventh fails, on purpose.

MCPToolRunTestsGeneratedTarget suite run ""7 ran, 6 passed, 1 failure""
"
Class {
	#name : 'MCPToolRunTestsGeneratedTarget',
	#superclass : 'TestCase',
	#instVars : [
		'number'
	],
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'building suites' }
MCPToolRunTestsGeneratedTarget class >> buildSuite [

	^ self suiteNumbered: (1 to: 7)
]

{ #category : 'building suites' }
MCPToolRunTestsGeneratedTarget class >> suiteNumbered: someNumbers [
	"One case of the same method for each of someNumbers."

	| suite |
	suite := self suiteClass named: self name asString.
	someNumbers do: [ :each | suite addTest: ((self selector: #testIsBelowSeven) number: each) ].
	^ suite
]

{ #category : 'accessing' }
MCPToolRunTestsGeneratedTarget >> number: anInteger [

	number := anInteger
]

{ #category : 'tests' }
MCPToolRunTestsGeneratedTarget >> testIsBelowSeven [
	"The case numbered seven fails, on purpose."

	self deny: number = 7 description: 'seven is one too many'
]
