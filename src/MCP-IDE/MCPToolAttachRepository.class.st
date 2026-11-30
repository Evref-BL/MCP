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
				  summary := (self summaryForAttaching: repository) , (self replacementNoteFor: creation replacedRepositories).
				  packageWarnings := (self registrationWarningsFor: repository withoutPackages: (String streamContents: [ :stream |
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

{ #category : 'private - errors' }
MCPToolAttachRepository >> requestedContextFor: request [

	^ (self creationFor: request) requestedDetails
]

{ #category : 'private - results' }
MCPToolAttachRepository >> summaryForAttaching: aRepository [

	^ String streamContents: [ :stream |
			  stream << 'Attached repository ' << aRepository name << ' at ' << aRepository location fullName << ', '
			  << (self headPhraseFor: aRepository) << ', ' << (self sourcesPhraseFor: aRepository) << '.'
			  << (self projectFileNoteFor: aRepository) ]
]

{ #category : 'private - specs' }
MCPToolAttachRepository >> toolSpec [

	^ {
		  (#title -> 'Attach Repository').
		  (#description -> 'Register an existing Git checkout without creating repository files, and optionally attach packages.').
		  (#action -> 'attach').
		  (#referenceInputProperties -> #(  )).
		  (#inputProperties -> {
			   (self schemaPropertyNamed: 'repository' type: 'string' description: 'Repository name to register in the image.').
			   (self schemaPropertyNamed: 'location' type: 'string' description: 'Absolute path of the existing Git checkout to register.').
			   (self
				    schemaPropertyNamed: 'subdirectory'
				    type: 'string'
				    description: 'Optional source subdirectory for packages managed by this repository.').
			   (self
				    stringArraySchemaNamed: 'packages'
				    description: 'Package names to manage initially from the attached checkout.'
				    itemDescription: 'A package name.') }).
		  (#requiredProperties -> #( 'repository' 'location' )) } asDictionary
]
