"
The definitions that a tree of changes of Iceberg, or its diff, adds or changes in each package, as they are after the change. I visit the tree as Iceberg does to load it, and take what it then gives to the loader of Monticello. What the tree removes does not matter to me.

	tree accept: (collector := MCPTreeDefinitionCollector new).
	collector snapshots
"
Class {
	#name : 'MCPTreeDefinitionCollector',
	#superclass : 'IceMCSnapshotPatchVisitor',
	#instVars : [
		'definitions',
		'snapshots'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'patching' }
MCPTreeDefinitionCollector >> addDefinition: aDefinition [

	definitions add: aDefinition
]

{ #category : 'initialization' }
MCPTreeDefinitionCollector >> initialize [

	super initialize.
	patcher := self.
	snapshots := Dictionary new
]

{ #category : 'patching' }
MCPTreeDefinitionCollector >> modifyDefinition: oldDefinition to: newDefinition [

	self addDefinition: newDefinition
]

{ #category : 'patching' }
MCPTreeDefinitionCollector >> removeDefinition: aDefinition [
	"The image has nothing to load for it."

	
]

{ #category : 'accessing' }
MCPTreeDefinitionCollector >> snapshots [
	"By the name of the package."

	^ snapshots
]

{ #category : 'visiting' }
MCPTreeDefinitionCollector >> visitTreeNode: aNode [
	"What is outside the packages is a directory or a file."

	aNode definition isPackageDefinition ifTrue: [
			definitions := OrderedCollection new.
			super visitTreeNode: aNode.
			snapshots at: aNode key asString put: (MCSnapshot fromDefinitions: definitions).
			definitions := nil.
			^ self ].
	definitions ifNil: [ self visitChildrenOf: aNode ] ifNotNil: [ super visitTreeNode: aNode ]
]
