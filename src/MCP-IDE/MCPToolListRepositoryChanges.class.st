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
MCPToolListRepositoryChanges >> dataForImageModifiedPackages: packageNames modifiedPaths: paths kept: keptNames [
	"The two layers apart: the packages whose contents in the image differ from the checkout's files, which is what an export would change, and the files git sees changed in the checkout. Then what the files hold and the image could not load, which an export would keep."

	^ self dataKeepingNonEmpty: {
			  (#imageModifiedPackages -> packageNames).
			  (#modifiedPaths -> paths).
			  (#kept -> keptNames) }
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
	"Compare the packages that may differ with the checkout's files and read the checkout's git status. When an export would refuse, say so, and name the methods Pharo rewrote by itself that it would write. When git fails, answer what the image has changed, and say that the rest is unknown."

	| gitWarnings headWarnings imageModifiedPackageNames keptNames modifiedPaths repository summary |
	gitWarnings := #(  ).
	^ self
		  executeOperationFor: request
		  work: [
				  | export |
				  repository := self repositoryFor: request.
				  export := MCPExportRepositoryCommand repository: repository.
				  headWarnings := export headWarnings.
				  imageModifiedPackageNames := export differingPackageNames.
				  keptNames := export keptNames.
				  modifiedPaths := export gitPathsFrom: [ export modifiedPathsFromGitStatusIn: repository ] ifFailed: [ :warning |
						                   gitWarnings := { warning }.
						                   nil ].
				  summary := self
					             summaryForChangesOf: repository
					             imageModifiedPackages: imageModifiedPackageNames
					             modifiedPaths: modifiedPaths
					             export: export ]
		  successResult: [ :warnings |
				  self
					  successResultText: summary
					  data:
					  (self
						   dataForImageModifiedPackages: imageModifiedPackageNames
						   modifiedPaths: (modifiedPaths ifNil: [ #(  ) ])
						   kept: keptNames)
					  warnings: (MCPRewrittenSenders warningsForPackagesNamed: imageModifiedPackageNames) , warnings , gitWarnings , headWarnings ]
]

{ #category : 'private - results' }
MCPToolListRepositoryChanges >> summaryForChangesOf: aRepository imageModifiedPackages: packageNames modifiedPaths: paths export: anExport [
	"Whether either side holds something its last commit does not, what the files hold otherwise though an export would leave it, and what the image lost of the repository's packages since its last save, which neither side holds. The paths are nil when git failed: only the image's side is then known."

	| changed |
	changed := packageNames isNotEmpty or: [ paths isNotNil and: [ paths isNotEmpty ] ].
	^ MCPToolListLostChanges
		  summary: (String streamContents: [ :stream |
			   stream << 'Repository ' << aRepository name.
			   changed
				   ifTrue: [ stream << ' has uncommitted changes.' ]
				   ifFalse: [
					   stream << (paths ifNil: [ ': ' ] ifNotNil: [ ' has no uncommitted changes: ' ]) << anExport agreementText
						   << (paths ifNil: [ '.' ] ifNotNil: [ ' and git sees none.' ]) ].
			   stream << anExport otherCodeInFilesText ])
		  notingLostChangesToPackagesNamed: (self packageNamesRegisteredIn: aRepository)
		  classesNamed: #(  )
]

{ #category : 'private - specs' }
MCPToolListRepositoryChanges >> toolSpec [

	^ {
		  (#title -> 'List Repository Changes').
		  (#description
		   ->
		   'List what a registered repository has changed, on both sides and without writing anything. It names the packages that an export would change, the files git sees changed in the checkout, and the packages whose files hold other code that an export would leave. Ask it before saying work is uncommitted: the user may have committed through Iceberg.').
		  (#action -> 'diff').
		  (#requiredProperties -> #( 'repository' )) } asDictionary
]
