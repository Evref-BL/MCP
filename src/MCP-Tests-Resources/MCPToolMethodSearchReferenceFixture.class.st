"
Fixture class that references methods and classes for method-search tests.
"
Class {
	#name : 'MCPToolMethodSearchReferenceFixture',
	#superclass : 'Object',
	#category : 'MCP-Tests-Resources-MethodSearch',
	#package : 'MCP-Tests-Resources',
	#tag : 'MethodSearch'
}

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture class >> MCPToolMethodSearchReferenceTarget [

	^ 'class-selector-target'
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture class >> classSendShared [

	^ self sharedTarget
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture class >> mcpImageScopeUniqueTarget [

	^ 'class-image-scope-target'
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture class >> referenceExtensionTarget [

	^ MCPToolMethodSearchReferenceTarget
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture class >> sendExistingClassNamedSelector [

	^ self MCPToolMethodSearchReferenceTarget
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture class >> sharedTarget [

	^ 'class-target'
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture >> MCPToolMethodSearchReferenceTarget [

	^ 'instance-selector-target'
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture >> instanceSendShared [

	^ self sharedTarget
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture >> mcpImageScopeUniqueTarget [

	^ 'instance-image-scope-target'
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture >> referenceExtensionTarget [

	^ MCPToolMethodSearchReferenceTarget new
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture >> sendExistingClassNamedSelector [

	^ self MCPToolMethodSearchReferenceTarget
]

{ #category : 'accessing' }
MCPToolMethodSearchReferenceFixture >> sharedTarget [

	^ 'instance-target'
]
