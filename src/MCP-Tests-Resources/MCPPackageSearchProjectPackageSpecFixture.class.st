"
I stand for the specification of a package in a Metacello project. `MCPPackageSearchProjectRegistrationFixture` makes me from a package name.

## Variables

### Instance variables

- **name** (`String`): the name of the package.
"
Class {
	#name : 'MCPPackageSearchProjectPackageSpecFixture',
	#superclass : 'Object',
	#instVars : [
		'name'
	],
	#category : 'MCP-Tests-Resources-Packages',
	#package : 'MCP-Tests-Resources',
	#tag : 'Packages'
}

{ #category : 'instance creation' }
MCPPackageSearchProjectPackageSpecFixture class >> named: aName [

	^ self new
		  name: aName;
		  yourself
]

{ #category : 'accessing' }
MCPPackageSearchProjectPackageSpecFixture >> name [

	^ name
]

{ #category : 'accessing' }
MCPPackageSearchProjectPackageSpecFixture >> name: aString [

	name := aString
]
