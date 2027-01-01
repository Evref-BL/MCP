"
Test double for a repository head commit.
"
Class {
	#name : 'MCPTestRepositoryCommit',
	#superclass : 'Object',
	#instVars : [
		'id'
	],
	#category : 'MCP-Tests-Resources-Repositories',
	#package : 'MCP-Tests-Resources',
	#tag : 'Repositories'
}

{ #category : 'instance creation' }
MCPTestRepositoryCommit class >> id: aString [

	^ self new
		  id: aString;
		  yourself
]

{ #category : 'accessing' }
MCPTestRepositoryCommit >> comment [

	^ ''
]

{ #category : 'accessing' }
MCPTestRepositoryCommit >> fileSystem [

	^ FileSystem memory root
]

{ #category : 'accessing' }
MCPTestRepositoryCommit >> id [

	^ id ifNil: [ '' ]
]

{ #category : 'accessing' }
MCPTestRepositoryCommit >> id: aString [

	id := aString
]

{ #category : 'testing' }
MCPTestRepositoryCommit >> isNoCommit [

	^ false
]

{ #category : 'accessing' }
MCPTestRepositoryCommit >> project [

	^ IceUnbornProject new
]
