"
Test double for an Iceberg working copy used by repository tool tests.
"
Class {
	#name : 'MCPTestRepositoryWorkingCopy',
	#superclass : 'Object',
	#instVars : [
		'repository',
		'packageNames',
		'modifiedPackages',
		'referenceCommit',
		'packageNamesDifferingFromReference'
	],
	#category : 'MCP-Tests-Resources-Repositories',
	#package : 'MCP-Tests-Resources',
	#tag : 'Repositories'
}

{ #category : 'instance creation' }
MCPTestRepositoryWorkingCopy class >> packageNames: packageNameCollection modifiedPackages: modifiedPackageCollection [

	^ self new
		  packageNames: packageNameCollection;
		  modifiedPackages: modifiedPackageCollection;
		  yourself
]

{ #category : 'API - commits' }
MCPTestRepositoryWorkingCopy >> adoptCommit: aCommit [

	self referenceCommit = aCommit ifTrue: [ ^ self ].
	referenceCommit := aCommit.
	self repository ifNotNil: [ :owningRepository |
			owningRepository recordAction: 'adoptCommit:' , aCommit id asString.
			owningRepository modifiedPackageNames: #(  ) ]
]

{ #category : 'actions' }
MCPTestRepositoryWorkingCopy >> discardChanges [

	(modifiedPackages ifNil: [ #(  ) ]) do: [ :each | each beDirty: false ].
	self repository recordAction: 'discard'
]

{ #category : 'actions' }
MCPTestRepositoryWorkingCopy >> forceCalculateDirtyPackages [
	"Mark the loaded packages whose image differs from the reference commit, as Iceberg does: here, those the test named."

	self loadedPackages do: [ :each | each beDirty: (self packageNamesDifferingFromReference includes: each name) ]
]

{ #category : 'testing' }
MCPTestRepositoryWorkingCopy >> isModified [

	^ self modifiedPackages isNotEmpty
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> loadedPackages [

	^ modifiedPackages ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> modifiedPackages [

	^ (modifiedPackages ifNil: [ #(  ) ]) select: #isDirty
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> modifiedPackages: aCollection [

	modifiedPackages := aCollection ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> packageNames [

	^ packageNames ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> packageNames: aCollection [

	packageNames := aCollection ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> packageNamesDifferingFromReference [

	^ packageNamesDifferingFromReference ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> packageNamesDifferingFromReference: aCollection [
	"The packages whose image differs from the reference commit, whichever commit that is."

	packageNamesDifferingFromReference := aCollection
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> packages [

	^ #(  )
]

{ #category : 'API - commits' }
MCPTestRepositoryWorkingCopy >> referenceCommit [

	^ referenceCommit ifNil: [ MCPTestRepositoryCommit id: '' ]
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> referenceCommit: aCommit [

	referenceCommit := aCommit
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> repository [

	^ repository
]

{ #category : 'accessing' }
MCPTestRepositoryWorkingCopy >> repository: aRepository [

	repository := aRepository
]
