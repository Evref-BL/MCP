"
Fixture whose suite holds cases of another test class, as DocCommentsReleaseTest does with the examples in Pharo's comments: two that the other class's own suite does not hold, which both fail, on purpose.

MCPToolRunTestsBorrowingTarget suite run ""2 ran, 0 passed, 2 failures""
"
Class {
	#name : 'MCPToolRunTestsBorrowingTarget',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Resources-RunTests',
	#package : 'MCP-Tests-Resources',
	#tag : 'RunTests'
}

{ #category : 'building suites' }
MCPToolRunTestsBorrowingTarget class >> buildSuite [

	^ MCPToolRunTestsGeneratedTarget suiteNumbered: #( 7 7 )
]
