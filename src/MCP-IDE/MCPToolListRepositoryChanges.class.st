"
Reads both sides of the repository, the image and the checkout, and writes nothing.
"
Class {
	#name : 'MCPToolListRepositoryChanges',
	#superclass : 'MCPToolRepositoryOperation',
	#category : 'MCP-IDE-Tools',
	#package : 'MCP-IDE',
	#tag : 'Tools'
}

{ #category : 'metadata' }
MCPToolListRepositoryChanges class >> toolName [

	^ 'repository_change_list'
]

{ #category : 'metadata' }
MCPToolListRepositoryChanges >> additionalKeywords [

	^ super additionalKeywords , #( 'diff' 'status' 'change' 'modified' 'dirty' 'committed' 'uncommitted' 'unsaved' )
]

{ #category : 'metadata' }
MCPToolListRepositoryChanges >> annotations [

	^ MCPStructureToolAnnotations readOnly
]

{ #category : 'private - results' }
MCPToolListRepositoryChanges >> dataForImageModifiedPackages: packageNames modifiedPaths: paths [
	"The two layers apart: the packages whose contents in the image differ from the checkout's files, which is what an export would change, and the files git sees changed in the checkout."

	^ self dataKeepingNonEmpty: {
			  (#imageModifiedPackages -> packageNames).
			  (#modifiedPaths -> paths) }
]

{ #category : 'metadata' }
MCPToolListRepositoryChanges >> defaultExposure [

	^ 'static'
]

{ #category : 'private - errors' }
MCPToolListRepositoryChanges >> failureSummaryPrefixFor: request [

	^ 'Failed to list repository changes: '
]

{ #category : 'private - execution' }
MCPToolListRepositoryChanges >> mutateWith: request [
	"Compare the packages that may differ with the checkout's files and read the checkout's git status. When git moved HEAD outside the image, say so: the image then refers to a commit the files no longer hold."

	| imageModifiedPackageNames lagWarnings modifiedPaths repository |
	^ self
		  executeOperationFor: request
		  work: [
				  | steps |
				  repository := self repositoryFor: request.
				  steps := MCPRepositoryWorkingCopyCommand new.
				  lagWarnings := steps referenceLagWarningsFor: repository.
				  imageModifiedPackageNames := steps imageDifferingPackageNamesFor: repository.
				  modifiedPaths := steps modifiedPathsFromGitStatusIn: repository ]
		  successResult: [ :warnings |
				  self
					  successResultText:
					  (self summaryForChangesOf: repository imageModifiedPackages: imageModifiedPackageNames modifiedPaths: modifiedPaths)
					  data: (self dataForImageModifiedPackages: imageModifiedPackageNames modifiedPaths: modifiedPaths)
					  warnings: warnings , lagWarnings ]
]

{ #category : 'private - results' }
MCPToolListRepositoryChanges >> summaryForChangesOf: aRepository imageModifiedPackages: packageNames modifiedPaths: paths [
	"Whether either side holds something its last commit does not, and what the image lost of the repository's packages since its last save, which neither side holds."

	^ MCPToolListLostChanges
		  summary: (String streamContents: [ :stream |
					   stream << 'Repository ' << aRepository name << ((packageNames isNotEmpty or: [ paths isNotEmpty ])
						    ifTrue: [ ' has uncommitted changes.' ]
						    ifFalse: [ ' has no uncommitted changes: the image matches its files and git sees none.' ]) ])
		  notingLostChangesToPackagesNamed: (self packageNamesRegisteredIn: aRepository)
		  classesNamed: #(  )
]

{ #category : 'private - specs' }
MCPToolListRepositoryChanges >> toolSpec [

	^ {
		  (#title -> 'List Repository Changes').
		  (#description
		   ->
		   'List what a registered repository has changed, on both sides and without writing anything. It names the packages whose contents in the image differ from the checkout''s files, which is what an export would change, and the files git sees changed in the checkout. Ask it before saying work is uncommitted: the user may have committed through Iceberg.').
		  (#action -> 'diff').
		  (#requiredProperties -> #( 'repository' )) } asDictionary
]
