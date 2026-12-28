"
Registers a checkout that already exists, leaving it as it is.
"
Class {
	#name : 'MCPToolAttachRepository',
	#superclass : 'MCPToolRepositoryOperation',
	#category : 'MCP-IDE-Tools',
	#package : 'MCP-IDE',
	#tag : 'Tools'
}

{ #category : 'metadata' }
MCPToolAttachRepository class >> toolName [

	^ 'repository_attach'
]

{ #category : 'metadata' }
MCPToolAttachRepository >> annotations [
	"Registering a checkout writes nothing in it"

	^ MCPStructureToolAnnotations additive
]

{ #category : 'private - errors' }
MCPToolAttachRepository >> failureSummaryPrefixFor: request [

	^ String streamContents: [ :stream |
		  stream << 'Failed to attach repository ' << (request stringArgumentNamed: 'repository') << ': ' ]
]

{ #category : 'private - execution' }
MCPToolAttachRepository >> mutateWith: request [
	"Register the checkout and give it packages."

	| creation packageWarnings repository summary |
	creation := self creationFor: request.
	^ self
		  executeOperationFor: request
		  work: [
				  repository := creation attach.
				  summary := (self summaryForAttaching: repository by: creation) , (self replacementNoteFor: creation replacedRepositories).
				  packageWarnings := (self projectFileWarningsFor: repository by: creation)
				                     , (self registrationWarningsFor: repository withoutPackages: (String streamContents: [ :stream |
							                       stream << 'Repository ' << repository name
							                       << ' has no packages; repository_update addPackages adds them.' ]))
				                     ,
				                     (self
					                      warningsForPackagesNamed: (request stringCollectionArgumentNamed: 'packages')
					                      inNeitherImageNorCheckoutOf: repository) ]
		  successResult: [ :warnings |
		  self successResultText: summary data: (self dataForPackagesOf: repository) warnings: warnings , packageWarnings ]
]

{ #category : 'private - results' }
MCPToolAttachRepository >> projectFileWarningsFor: aRepository by: aCreation [
	"A .project attach could not read leaves the sources at the root, which the caller did not ask for."

	aCreation uncommittedProjectFile = #unread ifFalse: [ ^ #(  ) ].
	^ { (String streamContents: [ :stream |
			   stream << 'Repository ' << aRepository name
			   <<
			   ' has a .project that does not parse, so its sources are taken to be at its root. Fix the file and attach again, or give subdirectory.' ]) }
]

{ #category : 'private - results' }
MCPToolAttachRepository >> replacementNoteFor: replacedRepositories [
	"Say which registrations of its name, with no checkout, the attached checkout took the place of."

	replacedRepositories ifEmpty: [ ^ '' ].
	^ String streamContents: [ :stream |
			  replacedRepositories size = 1
				  ifTrue: [
						  stream << ' It takes the place of the registration of that name, '.
						  replacedRepositories anyOne location
							  ifNil: [ stream << 'which had no location.' ]
							  ifNotNil: [ :aReference | stream << 'whose location, ' << aReference pathString << ', held nothing.' ] ]
				  ifFalse: [
						  stream << ' It takes the place of the ' << replacedRepositories size printString
						  << ' registrations of that name, which had no checkout.' ] ]
]

{ #category : 'private - repository' }
MCPToolAttachRepository >> repositoryReadFor: request [
	"Nothing registers it while attach reads it."

	^ (self creationFor: request) unregisteredRepository
]

{ #category : 'private - errors' }
MCPToolAttachRepository >> requestedContextFor: request [

	^ (self creationFor: request) requestedDetails
]

{ #category : 'private - results' }
MCPToolAttachRepository >> summaryForAttaching: aRepository by: aCreation [
	"A source directory read from a .project HEAD does not hold is named with where it came from. That file already says what the project says, so no export is to write it."

	^ String streamContents: [ :stream |
			  stream << 'Attached repository ' << aRepository name << ' at ' << aRepository location fullName << ', '
			  << (self headPhraseFor: aRepository) << ', ' << (self sourcesPhraseFor: aRepository).
			  aCreation uncommittedProjectFile = #read
				  ifTrue: [ stream << ', read from its .project, which is not committed yet.' ]
				  ifFalse: [ stream << '.' << (self projectFileNoteFor: aRepository) ] ]
]

{ #category : 'private - specs' }
MCPToolAttachRepository >> toolSpec [

	^ {
		  (#title -> 'Attach Repository').
		  (#description -> 'Register an existing Git checkout and every package it holds, without creating repository files.').
		  (#action -> 'attach').
		  (#referenceInputProperties -> #(  )).
		  (#inputProperties -> {
			   (self schemaPropertyNamed: 'repository' type: 'string' description: 'Repository name to register in the image.').
			   (self schemaPropertyNamed: 'location' type: 'string' description: 'Absolute path of the existing Git checkout to register.').
			   (self
				    schemaPropertyNamed: 'subdirectory'
				    type: 'string'
				    description:
				    'Directory inside the checkout holding the package sources, such as src. Defaults to the one its .project names, committed or not.').
			   (self
				    stringArraySchemaNamed: 'packages'
				    description: 'Names of new packages to register besides those the checkout holds, which are all registered.'
				    itemDescription: 'A package name.') }).
		  (#requiredProperties -> #( 'repository' 'location' )) } asDictionary
]
