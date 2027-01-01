"
I am a package scope whose Metacello registrations the test gives, instead of reading the ones of the image.

## Variables

### Instance variables

- **projectRegistrations** (`Collection of MCPPackageSearchProjectRegistrationFixture`): the registrations to answer.
"
Class {
	#name : 'MCPPackageScopeQueryTestDouble',
	#superclass : 'MCPPackageScopeQuery',
	#instVars : [
		'projectRegistrations'
	],
	#category : 'MCP-Tests-Resources-Packages',
	#package : 'MCP-Tests-Resources',
	#tag : 'Packages'
}

{ #category : 'private - querying' }
MCPPackageScopeQueryTestDouble >> projectRegistrations [

	^ projectRegistrations ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPPackageScopeQueryTestDouble >> projectRegistrations: aCollection [

	projectRegistrations := aCollection
]
