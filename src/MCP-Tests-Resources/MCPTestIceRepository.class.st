"
Test double for IceRepository used by repository tool tests. It keeps repository metadata in memory.
"
Class {
	#name : 'MCPTestIceRepository',
	#superclass : 'IceRepository',
	#instVars : [
		'location',
		'branchName',
		'headDescription',
		'remoteNames',
		'actionLog',
		'modifiedPackages',
		'headCommitId',
		'isDetachedHead'
	],
	#category : 'MCP-Tests-Resources-Repositories',
	#package : 'MCP-Tests-Resources',
	#tag : 'Repositories'
}

{ #category : 'instance creation' }
MCPTestIceRepository class >> named: aName location: aLocation [

	^ self new
		  name: aName;
		  location: aLocation;
		  yourself
]

{ #category : 'accessing' }
MCPTestIceRepository >> actionLog [

	^ actionLog ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTestIceRepository >> branchName [

	^ branchName ifNil: [ '' ]
]

{ #category : 'accessing' }
MCPTestIceRepository >> branchName: aString [

	branchName := aString
]

{ #category : 'accessing' }
MCPTestIceRepository >> head [

	^ MCPTestRepositoryHead repository: self
]

{ #category : 'accessing' }
MCPTestIceRepository >> headCommit [

	^ MCPTestRepositoryCommit id: self headCommitId
]

{ #category : 'accessing' }
MCPTestIceRepository >> headCommitId [

	^ headCommitId ifNil: [ '' ]
]

{ #category : 'accessing' }
MCPTestIceRepository >> headCommitId: aString [

	headCommitId := aString
]

{ #category : 'accessing' }
MCPTestIceRepository >> headDescription [

	^ headDescription ifNil: [ '' ]
]

{ #category : 'accessing' }
MCPTestIceRepository >> headDescription: aString [

	headDescription := aString
]

{ #category : 'initialization' }
MCPTestIceRepository >> initialize [
	"Super initialization reaches libgit-backed Iceberg state; keep this test double in memory."

	<ignoreChanelCleaners: #( ChanelEnsureSuperIsCalledCleaner )>
	branchName := 'main'.
	headDescription := 'initial'.
	remoteNames := #(  ).
	actionLog := OrderedCollection new.
	modifiedPackages := #(  ).
	self workingCopy: (MCPTestRepositoryWorkingCopy packageNames: #(  ) modifiedPackages: #(  ))
]

{ #category : 'testing' }
MCPTestIceRepository >> isDetachedHead [

	^ isDetachedHead ifNil: [ false ]
]

{ #category : 'testing' }
MCPTestIceRepository >> isDetachedHead: aBoolean [

	isDetachedHead := aBoolean
]

{ #category : 'testing' }
MCPTestIceRepository >> isMissing [

	^ false
]

{ #category : 'testing' }
MCPTestIceRepository >> isModified [

	^ self modifiedPackages isNotEmpty
]

{ #category : 'accessing' }
MCPTestIceRepository >> location [

	^ location
]

{ #category : 'accessing' }
MCPTestIceRepository >> location: aLocation [

	location := aLocation
]

{ #category : 'accessing' }
MCPTestIceRepository >> modifiedPackageNames: aCollection [

	modifiedPackages := (aCollection ifNil: [ #(  ) ]) collect: [ :each | MCPTestRepositoryModifiedPackage named: each ].
	self workingCopy modifiedPackages: modifiedPackages
]

{ #category : 'accessing' }
MCPTestIceRepository >> modifiedPackages [

	^ self workingCopy modifiedPackages
]

{ #category : 'actions' }
MCPTestIceRepository >> recordAction: anActionName [

	actionLog ifNil: [ actionLog := OrderedCollection new ].
	actionLog add: anActionName
]

{ #category : 'accessing' }
MCPTestIceRepository >> remoteNames [

	^ remoteNames ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTestIceRepository >> remoteNames: aCollection [

	remoteNames := aCollection ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPTestIceRepository >> remotes [

	^ self remoteNames collect: [ :each | MCPTestRepositoryRemote named: each repository: self ]
]

{ #category : 'accessing' }
MCPTestIceRepository >> subdirectory [

	^ ''
]

{ #category : 'accessing' }
MCPTestIceRepository >> subdirectoryPath [

	^ Path from: self subdirectory
]
