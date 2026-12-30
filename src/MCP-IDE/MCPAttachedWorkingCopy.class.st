"
The working copy of an MCPAttachedRepository. Iceberg loads the changes of a pull, a merge, a checkout of a branch and a discard through me, and announces none of these loads. So I record what each of them leaves out of the image, as MCPUnloadedCode explains.
"
Class {
	#name : 'MCPAttachedWorkingCopy',
	#superclass : 'IceWorkingCopy',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'private - changes' }
MCPAttachedWorkingCopy >> loadChangesInWorkingCopy: aTree [
	"Whoever runs the load can stop it where it warns of what is missing. When the image had changes, what the tree defines and the image lacks can then be what those changes removed, so only the files tell what could not be loaded."

	| code hadChanges |
	code := MCPUnloadedCode in: repository.
	hadChanges := self modifiedPackages isNotEmpty.
	[ super loadChangesInWorkingCopy: aTree ] ifCurtailed: [
			hadChanges
				ifTrue: [ code recordWhatTheImageLacks ]
				ifFalse: [ code recordLoadOfTree: aTree ] ].
	code recordLoadOfTree: aTree
]
