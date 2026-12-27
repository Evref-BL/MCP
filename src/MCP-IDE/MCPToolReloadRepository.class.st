"
For an image whose checkout moved underneath it.
"
Class {
	#name : 'MCPToolReloadRepository',
	#superclass : 'MCPToolRepositoryOperation',
	#category : 'MCP-IDE-Tools',
	#package : 'MCP-IDE',
	#tag : 'Tools'
}

{ #category : 'metadata' }
MCPToolReloadRepository class >> toolName [

	^ 'repository_reload'
]

{ #category : 'metadata' }
MCPToolReloadRepository >> additionalKeywords [
	"The words an agent reaches for after moving the checkout from a shell."

	^ super additionalKeywords , #( 'reload' 'stale' 'checkout' 'switch' 'pull' 'branch' )
]

{ #category : 'private - results' }
MCPToolReloadRepository >> dataForPackageNames: packageNames removedNames: removedNames [

	^ (self dataForPackageNames: packageNames)
		  addAll: (self dataKeepingNonEmpty: { (#removed -> removedNames) });
		  yourself
]

{ #category : 'private - errors' }
MCPToolReloadRepository >> failureSummaryPrefixFor: request [

	^ 'Failed to reload repository: '
]

{ #category : 'private - execution' }
MCPToolReloadRepository >> mutateWith: request [
	"Load the packages the image has from the checkout's files, replacing what the image holds of them, adopt the HEAD commit, and have Metacello know that the project now comes from the checkout."

	| packageNames removedNames repository |
	^ self
		  executeOperationFor: request
		  work: [
				  | steps |
				  repository := self repositoryFor: request.
				  steps := MCPRepositoryCommand new.
				  packageNames := steps sortedStringsFrom: ((steps loadedPackagesAtHeadOf: repository) collect: [ :each | each name ]).
				  removedNames := steps namesOfDefinitions: (steps loadLoadedPackagesFromDiskIn: repository).
				  steps registerInMetacelloBaselinesOf: repository ]
		  successResult: [ :warnings |
				  self
					  successResultText: (self summaryForReloadOf: repository packageNames: packageNames) , (self removalNoteFor: removedNames)
					  data: (self dataForPackageNames: packageNames removedNames: removedNames)
					  warnings: warnings ]
]

{ #category : 'private - results' }
MCPToolReloadRepository >> removalNoteFor: removedNames [
	"Reload removes what the image holds and the files do not; say how much."

	removedNames ifEmpty: [ ^ '' ].
	^ String streamContents: [ :stream |
			  stream << ' It removed ' << removedNames size printString << (removedNames size = 1
				   ifTrue: [ ' definition' ]
				   ifFalse: [ ' definitions' ]) << ' the files do not hold.' ]
]

{ #category : 'private - results' }
MCPToolReloadRepository >> summaryForReloadOf: aRepository packageNames: packageNames [
	"Reload loads only the packages the image has. When the image has none of those the repository registers, it loaded nothing: say so, and say of each registered package whether the checkout holds it."

	| inCheckout registeredNames steps |
	packageNames ifNotEmpty: [
			^ String streamContents: [ :stream |
				  stream << 'Reloaded repository ' << aRepository name << ' from its files, ' << (self headPhraseFor: aRepository) << '.' ] ].
	steps := MCPRepositoryCommand new.
	registeredNames := steps sortedStringsFrom: (self packageNamesRegisteredIn: aRepository).
	registeredNames ifEmpty: [
			^ String streamContents: [ :stream |
					  stream << 'Repository ' << aRepository name
					  <<
					  ' has no packages, so reload loaded nothing. repository_update addPackages registers them, and reload then loads those the image has.' ] ].
	inCheckout := registeredNames select: [ :each | steps checkoutOf: aRepository holdsPackageNamed: each ].
	^ String streamContents: [ :stream |
			  stream << 'None of the packages repository ' << aRepository name
			  << ' registers is in the image, so reload loaded nothing: it loads only the packages the image has.'.
			  inCheckout ifNotEmpty: [
					  stream << ' ' << (', ' join: inCheckout) << (inCheckout size = 1
						   ifTrue: [ ' is' ]
						   ifFalse: [ ' are' ]) << ' in the checkout but not in the image.' ].
			  registeredNames
				  reject: [ :each | inCheckout includes: each ]
				  thenDo: [ :each | stream << ' ' << (self warningForPackageInNeitherImageNorCheckoutNamed: each) ] ]
]

{ #category : 'private - specs' }
MCPToolReloadRepository >> toolSpec [

	^ {
		  (#title -> 'Reload Repository').
		  (#description
		   ->
		   'Load the packages this image has from the repository files on disk, replacing image-side changes, and align the image with the repository HEAD. Use after switching branch, pulling or any other checkout change made outside the image.').
		  (#action -> 'reload').
		  (#requiredProperties -> #( 'repository' )) } asDictionary
]
