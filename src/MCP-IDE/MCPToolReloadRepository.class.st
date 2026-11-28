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

	^ self dataKeepingNonEmpty: {
			  (#packages -> packageNames asArray).
			  (#removed -> removedNames) }
]

{ #category : 'private - errors' }
MCPToolReloadRepository >> failureSummaryPrefixFor: request [

	^ 'Failed to reload repository: '
]

{ #category : 'private - execution' }
MCPToolReloadRepository >> mutateWith: request [
	"Load the packages the image has from the checkout's files, replacing what the image holds of them, and adopt the HEAD commit."

	| packageNames removedNames repository |
	^ self
		  executeOperationFor: request
		  work: [
				  | steps |
				  repository := self repositoryFor: request.
				  steps := MCPRepositoryCommand new.
				  packageNames := steps sortedStringsFrom: (repository workingCopy loadedPackages collect: [ :each | each name ]).
				  removedNames := self namesOfRemovedDefinitions: (steps loadLoadedPackagesFromDiskIn: repository) ]
		  successResult: [ :warnings |
				  self
					  successResultText: (self summaryForReloadOf: repository packageNames: packageNames) , (self removalNoteFor: removedNames)
					  data: (self dataForPackageNames: packageNames removedNames: removedNames)
					  warnings: warnings ]
]

{ #category : 'private - results' }
MCPToolReloadRepository >> namesOfRemovedDefinitions: definitions [
	"The classes, traits and methods reload removed: a method as Class>>selector, a class-side one as Class class>>selector. A method of a removed class goes with its class, unnamed."

	| classNames methodNames |
	classNames := (definitions select: [ :each | each isKindOf: MCClassDefinition ] thenCollect: [ :each | each className asString ])
		              asSet.
	methodNames := definitions
		               select: [ :each | each isMethodDefinition and: [ (classNames includes: each className asString) not ] ]
		               thenCollect: [ :each |
				               String streamContents: [ :stream |
						               stream << each className.
						               each classIsMeta ifTrue: [ stream << ' class' ].
						               stream << '>>' << each selector ] ].
	^ (classNames asArray , methodNames asArray) sort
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
