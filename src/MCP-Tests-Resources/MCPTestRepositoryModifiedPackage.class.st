"
Test double for a modified Iceberg package used by repository tool tests.
"
Class {
	#name : 'MCPTestRepositoryModifiedPackage',
	#superclass : 'Object',
	#instVars : [
		'name'
	],
	#category : 'MCP-Tests-Resources-Repositories',
	#package : 'MCP-Tests-Resources',
	#tag : 'Repositories'
}

{ #category : 'instance creation' }
MCPTestRepositoryModifiedPackage class >> named: aName [

	^ self new
		  name: aName;
		  yourself
]

{ #category : 'accessing' }
MCPTestRepositoryModifiedPackage >> beDirty: aBoolean [

	aBoolean ifFalse: [ name := nil ]
]

{ #category : 'testing' }
MCPTestRepositoryModifiedPackage >> isDirty [

	^ name isNotNil
]

{ #category : 'accessing' }
MCPTestRepositoryModifiedPackage >> name [

	^ name
]

{ #category : 'accessing' }
MCPTestRepositoryModifiedPackage >> name: aString [

	name := aString
]
