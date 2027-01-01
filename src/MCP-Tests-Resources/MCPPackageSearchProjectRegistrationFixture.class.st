"
I stand for the registration of a Metacello project, so that the tests need no project loaded with Metacello. I am also my own project version.

## Variables

### Instance variables

- **projectName** (`String`): the name of the project.
- **packageNames** (`Collection of String`): the names of the packages that the project declares.
- **loadedInImage** (`Boolean`): whether the project counts as loaded.
"
Class {
	#name : 'MCPPackageSearchProjectRegistrationFixture',
	#superclass : 'Object',
	#instVars : [
		'projectName',
		'packageNames',
		'loadedInImage'
	],
	#category : 'MCP-Tests-Resources-Packages',
	#package : 'MCP-Tests-Resources',
	#tag : 'Packages'
}

{ #category : 'instance creation' }
MCPPackageSearchProjectRegistrationFixture class >> projectName: aProjectName packageNames: somePackageNames loadedInImage: aBoolean [

	^ self new
		  projectName: aProjectName;
		  packageNames: somePackageNames;
		  loadedInImage: aBoolean;
		  yourself
]

{ #category : 'accessing' }
MCPPackageSearchProjectRegistrationFixture >> loadedInImage [

	^ loadedInImage ifNil: [ false ]
]

{ #category : 'accessing' }
MCPPackageSearchProjectRegistrationFixture >> loadedInImage: aBoolean [

	loadedInImage := aBoolean
]

{ #category : 'accessing' }
MCPPackageSearchProjectRegistrationFixture >> packageNames [

	^ packageNames ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPPackageSearchProjectRegistrationFixture >> packageNames: aCollection [

	packageNames := aCollection
]

{ #category : 'accessing' }
MCPPackageSearchProjectRegistrationFixture >> packages [

	^ self packageNames collect: [ :eachName | MCPPackageSearchProjectPackageSpecFixture named: eachName ]
]

{ #category : 'accessing' }
MCPPackageSearchProjectRegistrationFixture >> projectName [

	^ projectName
]

{ #category : 'accessing' }
MCPPackageSearchProjectRegistrationFixture >> projectName: aString [

	projectName := aString
]

{ #category : 'accessing' }
MCPPackageSearchProjectRegistrationFixture >> projectVersion [

	^ self
]
