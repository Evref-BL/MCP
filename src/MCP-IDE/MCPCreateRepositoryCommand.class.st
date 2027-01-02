"
Creates or attaches a repository, for repository_create and repository_attach.

execute starts a repository with no history where nothing is yet: a location that does not exist is made; a directory that holds no file gets git init; and that directory, like a Git repository with no commit that holds no file, is then registered as attach registers a checkout, with a source directory made for it. Before writing anything it refuses a relative location, a name or location already registered, a package the image lacks, and any other location.

attach registers an existing Git checkout as it is, without writing to it, after the first two refusals and those of a location that does not exist or is no Git root. The registrations of its name that have no checkout, as a load from a remote leaves, do not refuse it: it takes their place, and replacedRepositories names them. Without a subdirectory, a checkout whose HEAD holds no .project takes its project from the .project it holds, and uncommittedProjectFile says what came of that. A checkout with no commit has the packages its source directory holds, and so does one attached with a subdirectory other than the one the .project at HEAD names.

attach also refuses the clones that libgit2 cannot read, and names the git commands that make them readable: one with extensions.worktreeConfig, and a partial one that left on its remote the files attach reads.

Each adds the requested packages to the repository and answers it.

"
Class {
	#name : 'MCPCreateRepositoryCommand',
	#superclass : 'MCPRepositoryCommand',
	#instVars : [
		'name',
		'location',
		'subdirectory',
		'packageNames',
		'verb',
		'locationState',
		'replacedRepositories',
		'uncommittedProjectFile'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPCreateRepositoryCommand class >> name: aName location: aLocation subdirectory: aSubdirectoryOrNil packageNames: packageNames [
	"A repository of that name at that absolute path, holding the packages from the source subdirectory, or from its root when there is none."

	^ self new
		  initializeName: aName
		  location: aLocation
		  subdirectory: aSubdirectoryOrNil
		  packageNames: packageNames
]

{ #category : 'private - location' }
MCPCreateRepositoryCommand >> addFilesIn: aDirectory under: aPrefix to: files ignoringGit: ignoresGit [
	"Three files are as many as a refusal names."

	(aDirectory children asArray sort: [ :left :right | left basename <= right basename ]) do: [ :each |
			| path |
			files size >= 3 ifTrue: [ ^ self ].
			path := aPrefix , each basename.
			(aPrefix isEmpty and: [ each basename = '.git' ])
				ifTrue: [ ignoresGit ifFalse: [ files add: path ] ]
				ifFalse: [
						(each isDirectory and: [ each isSymlink not ])
							ifTrue: [
									self
										addFilesIn: each
										under: path , '/'
										to: files
										ignoringGit: ignoresGit ]
							ifFalse: [ each basename = '.DS_Store' ifFalse: [ files add: path ] ] ] ]
]

{ #category : 'private' }
MCPCreateRepositoryCommand >> addRequestedPackagesTo: aRepository [

	packageNames do: [ :each | aRepository workingCopy addPackageNamed: each ]
]

{ #category : 'private - creating' }
MCPCreateRepositoryCommand >> asksForAnotherDirectoryThanHeadOf: aRepository [
	"Whether the subdirectory asked for is not the source directory the .project at HEAD names, which is the one Iceberg reads packages from. Compared by the segments of their paths: ./src and src/ are the directory src, and . is the root, as an empty name is."

	^ subdirectory isNotNil and: [
		  aRepository project isUnborn not and: [ (Path from: aRepository subdirectory) segments ~= (Path from: subdirectory) segments ] ]
]

{ #category : 'executing' }
MCPCreateRepositoryCommand >> attach [
	"Register the existing checkout at the location as it is, without writing to it, and give it its packages; answer the repository. It takes the place of the registrations of its name that have no checkout, once nothing refuses it."

	| checkoutLocation repository |
	verb := 'attach'.
	self refuseRelativeLocation.
	replacedRepositories := IceRepository repositories select: [ :each | each name asString = name and: [ each mcpHasCheckout not ] ].
	self refuseRegisteredNameOrLocation.
	checkoutLocation := self existingCheckoutLocation.
	repository := self registerCheckoutAt: checkoutLocation during: [ :each |
			              self
				              findSourcesOf: each;
				              readBaseOf: each.
			              replacedRepositories do: [ :replaced | replaced forget ] ].
	self addRequestedPackagesTo: repository.
	(MCPUnloadedCode in: repository) recordWhatTheImageLacks.
	^ repository
]

{ #category : 'private - location' }
MCPCreateRepositoryCommand >> checkoutHasNoCommit: aLocation [
	"Asked of a repository made for the question and never registered. Like the one attach registers, it reads the commit of a shallow clone."

	^ MCPIcebergCommitInfo isNoCommit: (self unregisteredRepositoryAt: aLocation) headCommit
]

{ #category : 'private - creating' }
MCPCreateRepositoryCommand >> createRepositoryIn: aLocationState [
	"A location that does not exist is made, an empty directory gets git init, and the empty Git repository is then registered as a checkout is."

	| reference |
	reference := location asFileReference.
	aLocationState = #emptyCheckout ifFalse: [
			reference ensureCreateDirectory.
			self initializeGitAt: reference ].
	^ self registerEmptyCheckoutAt: reference
]

{ #category : 'executing' }
MCPCreateRepositoryCommand >> execute [
	"Start the repository, register it and give it its packages, refusing before anything is written what create cannot do; answer the repository."

	| repository |
	verb := 'create'.
	self refuseRelativeLocation.
	self refuseRegisteredNameOrLocation.
	self refusePackagesNotInImage.
	locationState := self locationStateRefusingAnyOther.
	repository := self createRepositoryIn: locationState.
	self addRequestedPackagesTo: repository.
	^ repository
]

{ #category : 'private - location' }
MCPCreateRepositoryCommand >> existingCheckoutLocation [
	"The checkout attach registers, refused when nothing is there or when it is no Git root."

	| reference |
	reference := location asFileReference.
	reference exists ifFalse: [
			MCPCommandError
				signalErrorCode: #RepositoryLocationMissing
				message: (String streamContents: [ :stream | stream << self refusalPrefix << reference fullName << ' does not exist.' ])
				details: self requestedDetails ].
	(self isGitCheckoutRoot: reference) ifFalse: [
			MCPCommandError
				signalErrorCode: #RepositoryLocationNotGitRoot
				message: (String streamContents: [ :stream |
							 stream << self refusalPrefix << reference fullName
							 <<
							 ' is not the root of a Git checkout. repository_create starts a repository there if it holds no file; otherwise run git init there first.' ])
				details: self requestedDetails ].
	^ reference
]

{ #category : 'private - registering' }
MCPCreateRepositoryCommand >> findSourcesOf: aRepository [
	"Take the source directory from the caller, or from a .project not committed yet, and the packages it holds."

	| asksForAnotherDirectory |
	asksForAnotherDirectory := self asksForAnotherDirectoryThanHeadOf: aRepository.
	subdirectory
		ifNil: [ self readUncommittedProjectFileOf: aRepository ]
		ifNotNil: [ :value | self setSubdirectory: value on: aRepository ].
	(subdirectory isNotNil or: [ uncommittedProjectFile = #read ]) ifFalse: [ ^ self ].
	"A checkout without .project at HEAD had no source directory to read its packages from until now, and its marks were for the packages at its root."
	aRepository workingCopy refreshPackages.
	(asksForAnotherDirectory or: [ self checkoutHasNoCommit: aRepository location ]) ifTrue: [
		self takePackagesOfSourceDirectoryOf: aRepository ].
	aRepository workingCopy forceCalculateDirtyPackages
]

{ #category : 'private - location' }
MCPCreateRepositoryCommand >> firstFilesIn: aLocation ignoringGit: ignoresGit [
	"Up to three files aLocation holds, as paths from it with their segments joined by a slash, found by walking every level in name order. A .DS_Store, which macOS's Finder leaves, is no file. A .git at the top is passed over when ignoresGit, and is otherwise named as a file: only a Git root's .git is not one."

	| files |
	files := OrderedCollection new.
	self
		addFilesIn: aLocation
		under: ''
		to: files
		ignoringGit: ignoresGit.
	^ files asArray
]

{ #category : 'private - creating' }
MCPCreateRepositoryCommand >> initializeGitAt: aLocation [
	"git init, as Iceberg's own creator of repositories runs it."

	(IceLibgitRepository new
		 location: aLocation;
		 yourself) init
]

{ #category : 'initialization' }
MCPCreateRepositoryCommand >> initializeName: aName location: aLocation subdirectory: aSubdirectory packageNames: somePackageNames [

	name := aName.
	location := aLocation.
	subdirectory := aSubdirectory.
	packageNames := somePackageNames.
	replacedRepositories := #(  )
]

{ #category : 'private - location' }
MCPCreateRepositoryCommand >> isGitCheckoutRoot: aLocation [

	^ (IceRepositoryCreator isGitRoot: aLocation) or: [ self isLinkedGitWorktreeRoot: aLocation ]
]

{ #category : 'private - location' }
MCPCreateRepositoryCommand >> isLinkedGitWorktreeRoot: aLocation [

	^ aLocation isDirectory and: [
			  (aLocation / '.git') isFile and: [
					  (MCPGitRepositoryMetadata gitDirectoryOfGitFile: aLocation / '.git' in: aLocation)
						  ifNil: [ false ]
						  ifNotNil: [ :directory | directory exists ] ] ]
]

{ #category : 'accessing' }
MCPCreateRepositoryCommand >> locationState [
	"Where execute found the location: #absent, #empty or #emptyCheckout."

	^ locationState
]

{ #category : 'private - location' }
MCPCreateRepositoryCommand >> locationStateRefusingAnyOther [
	"Where create starts the repository: #absent where nothing exists yet, #empty in a directory that holds no file, #emptyCheckout in a Git repository with no commit that holds no file. Any other location is refused here, before anything is written."

	| files reference |
	reference := location asFileReference.
	reference exists ifFalse: [ ^ #absent ].
	reference isDirectory ifFalse: [ self signalLocationIsAFile: reference ].
	(self isGitCheckoutRoot: reference) ifTrue: [
			((self checkoutHasNoCommit: reference) and: [ (self firstFilesIn: reference ignoringGit: true) isEmpty ]) ifTrue: [
				^ #emptyCheckout ].
			self signalLocationIsACheckout: reference ].
	files := self firstFilesIn: reference ignoringGit: false.
	files ifNotEmpty: [ self signalLocation: reference holdsFiles: files ].
	^ #empty
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> matchingRegisteredRepositories [
	"The registered repositories that already have the requested name or location."

	| locationPath |
	locationPath := location asFileReference pathString.
	^ IceRepository repositories select: [ :each | each name asString = name or: [ each mcpLocationString = locationPath ] ]
]

{ #category : 'private - registering' }
MCPCreateRepositoryCommand >> readBaseOf: aRepository [
	"A registration it replaces can say the commit the image took its packages from, and else a repository of another name: a checkout is often named after its folder, and another worktree may be attached already. First come those that list every package of it that the image has. A registration that lists some still says what the image was built from. A checkout that lists some does not: a reload may have loaded these alone. A commit of another project says nothing of these packages, even where the clone holds it."

	| names others whole |
	names := self loadedPackageNamesOf: aRepository.
	others := self repositoriesSharingPackagesWith: aRepository.
	whole := others select: [ :each | (self sortedStringsFrom: each workingCopy packageNames) includesAll: names ].
	self
		readBaseCommitOf: aRepository
		from: replacedRepositories , whole , (others reject: [ :each | each mcpHasCheckout or: [ whole includes: each ] ]).
	(self class baseCommitIds includesKey: aRepository) ifTrue: [
		(MCPExportSinceBaseCommand repository: aRepository) acceptWhatHeadBrought ]
]

{ #category : 'private - creating' }
MCPCreateRepositoryCommand >> readUncommittedProjectFileOf: aRepository [
	"Iceberg reads the project from HEAD, so a .project not committed yet leaves the project unborn, with its sources at the root. Read the file from the checkout as Iceberg reads it from a commit, keeping every property, so that an export finds it saying what the project says. A file that does not parse to a dictionary is left unread, and uncommittedProjectFile says so."

	| file properties |
	aRepository project isUnborn ifFalse: [ ^ self ].
	file := aRepository location asFileReference / '.project'.
	file exists ifFalse: [ ^ self ].
	properties := [ file binaryReadStreamDo: [ :stream | STON fromStream: (ZnCharacterReadStream on: stream encoding: 'utf8') ] ]
		              on: Error
		              do: [ nil ].
	(properties isDictionary and: [ (properties at: 'srcDirectory' ifAbsent: [ '' ]) isString ]) ifFalse: [
		^ uncommittedProjectFile := #unread ].
	aRepository workingCopy basicSetProject: (IceBasicProject onProperties: properties commitish: aRepository workingCopy).
	aRepository workingCopy refreshRepositoryProperties.
	self adoptUncommittedPropertiesOf: aRepository.
	uncommittedProjectFile := #read
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> refusalPrefix [

	^ String streamContents: [ :stream | stream << 'Cannot ' << verb << ' repository ' << name << ': ' ]
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> refusePackagesNotInImage [
	"A repository registering a package the image lacks would only leave a registration to repair."

	packageNames
		detect: [ :each | (self packageOrganizer hasPackage: each) not ]
		ifFound: [ :packageName | self signalPackageNotInImageNamed: packageName ]
		ifNone: [ ]
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> refuseRegisteredNameOrLocation [
	"One name, or one location, would name two repositories. A registration attach takes the place of names none."

	| matches |
	matches := self matchingRegisteredRepositories reject: [ :each | replacedRepositories includes: each ].
	matches ifEmpty: [ ^ self ].
	matches
		detect: [ :each | each name asString = name and: [ each mcpLocationString ~= location asFileReference pathString ] ]
		ifFound: [ :repository | self signalNameRegisteredFor: repository among: matches ]
		ifNone: [ self signalLocationRegisteredFor: matches first among: matches ]
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> refuseRelativeLocation [
	"The image would resolve a relative location against its own working directory, which is not the caller's."

	location asFileReference isAbsolute ifTrue: [ ^ self ].
	MCPCommandError
		signalErrorCode: #RepositoryLocationNotAbsolute
		message: (String streamContents: [ :stream |
					 stream << self refusalPrefix << 'location ' << location
					 << ' is not an absolute path, and the image would resolve it against its own working directory, '
					 << FileSystem workingDirectory fullName << '. Give the full path.' ])
		details: self requestedDetails
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> refuseWorktreeConfigurationOf: aRepository [
	"Many versions of libgit2 open no repository that has extensions.worktreeConfig, which git sparse-checkout sets."

	[ aRepository repositoryHandle ]
		on: LGitAbstractError
		do: [ :error |
				(error messageText asString includesSubstring: 'extensions.worktreeconfig' caseSensitive: false) ifTrue: [
					self signalWorktreeConfigurationOf: aRepository ].
				error pass ]
]

{ #category : 'private - creating' }
MCPCreateRepositoryCommand >> registerCheckoutAt: aLocation during: aBlock [
	"Register the Git checkout at aLocation without writing to it, letting aBlock set the repository up before it is announced. It is an MCPAttachedRepository, whose checkout a Metacello load leaves where it is."

	| repository |
	repository := self unregisteredRepositoryAt: aLocation.
	self refuseWorktreeConfigurationOf: repository.
	repository pluginManager repositoryWillBeCreated: repository.
	repository workingCopy initializePackagesFromRepository.
	aBlock value: repository.
	repository pluginManager repositoryWasCreated: repository.
	repository register.
	^ repository
]

{ #category : 'private - creating' }
MCPCreateRepositoryCommand >> registerEmptyCheckoutAt: aLocation [
	"Its project is unborn: give it a source directory, as Iceberg's creator does, and make that directory. Nothing in .git is touched, so a remote set there before is kept."

	^ self registerCheckoutAt: aLocation during: [ :repository |
			  self setSubdirectory: (subdirectory ifNil: [ '' ]) on: repository.
			  (self repositorySourceDirectoryFor: repository) ensureCreateDirectory ]
]

{ #category : 'accessing' }
MCPCreateRepositoryCommand >> replacedRepositories [
	"The registrations of its name, with no checkout, that attach took the place of."

	^ replacedRepositories
]

{ #category : 'accessing' }
MCPCreateRepositoryCommand >> requestedDetails [
	"What a refusal says of the repository asked for."

	^ {
		  (#name -> name).
		  (#location -> location).
		  (#subdirectory -> (subdirectory ifNil: [ '' ])).
		  (#packages -> packageNames) } asDictionary
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> signalAlreadyRegistered: aMessage among: matches [

	MCPCommandError signalErrorCode: #RepositoryAlreadyRegistered message: aMessage details: (self requestedDetails copy
			 at: #matchingRepositories put: (matches collect: [ :each | each name asString ] as: Array) sort;
			 yourself)
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> signalLocation: aLocation holdsFiles: filePaths [

	MCPCommandError
		signalErrorCode: #RepositoryLocationNotEmpty
		message: (String streamContents: [ :stream |
					 stream << self refusalPrefix << aLocation fullName << ' already holds '.
					 filePaths size = 1
						 ifTrue: [ stream << 'a file, ' << filePaths first ]
						 ifFalse: [ stream << 'files, such as ' << (MCPCommandError joinedNames: filePaths) ].
					 stream
					 <<
					 '. Give a location that does not exist yet or holds no file; to keep what is there, run git init there and register it with repository_attach.' ])
		details: (self requestedDetails copy
				 at: #files put: filePaths;
				 yourself)
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> signalLocationIsACheckout: aLocation [

	MCPCommandError
		signalErrorCode: #RepositoryLocationIsCheckout
		message: (String streamContents: [ :stream |
				 stream << self refusalPrefix << aLocation fullName
				 << ' is already a Git checkout. Register it with repository_attach instead.' ])
		details: self requestedDetails
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> signalLocationIsAFile: aLocation [

	MCPCommandError
		signalErrorCode: #RepositoryLocationNotDirectory
		message: (String streamContents: [ :stream |
				 stream << self refusalPrefix << aLocation fullName
				 << ' is a file. Give a directory that does not exist yet or holds no file.' ])
		details: self requestedDetails
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> signalLocationRegisteredFor: aRepository among: matches [
	"A repository reads and writes one source directory, so using the registered one does not help a caller who asks for another."

	self
		signalAlreadyRegistered: (String streamContents: [ :stream |
					 stream << self refusalPrefix << 'repository ' << aRepository name << ' is already registered at '
					 << aRepository mcpLocationString.
					 (aRepository mcpHasCheckout and: [ self asksForAnotherDirectoryThanHeadOf: aRepository ])
						 ifTrue: [
								 stream << ', and a repository has one source directory. For ' << subdirectory
								 << ', attach another Git worktree, and leave the .project file that its export writes out of the commit.' ]
						 ifFalse: [ stream << '. Use it, or choose another location.' ] ])
		among: matches
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> signalNameRegisteredFor: aRepository among: matches [

	| registeredLocation |
	registeredLocation := aRepository mcpLocationString.
	self
		signalAlreadyRegistered: (String streamContents: [ :stream |
					 stream << self refusalPrefix << 'a repository of that name is already registered, '.
					 registeredLocation ifEmpty: [ stream << 'with no location' ] ifNotEmpty: [ stream << 'at ' << registeredLocation ].
					 stream << '. Choose another name.' ])
		among: matches
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> signalPackageNotInImageNamed: aPackageName [

	| suggestions |
	suggestions := MCPScopeNameSuggester packageSuggestionsFor: aPackageName.
	MCPCommandError
		signalErrorCode: #PackageNotFound
		message: (String streamContents: [ :stream |
					 stream << self refusalPrefix << 'package ' << aPackageName << ' does not exist.'.
					 suggestions ifNotEmpty: [ stream << ' Did you mean: ' << (', ' join: suggestions) << '.' ].
					 stream << ' Create the package first, or leave it out and add it later with repository_update addPackages.' ])
		details: {
				(#package -> aPackageName).
				(#suggestions -> suggestions) } asDictionary
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> signalWorktreeConfigurationOf: aRepository [
	"The settings that git keeps for this worktree alone would be lost without the extension, so the commands move them first. A clone that git sparse-checkout made is often a partial one too, which attach could not read either."

	| commands isPartial |
	commands := (self worktreeSettingsOf: aRepository) collect: [ :each |
			            self gitCommandFor: aRepository arguments: {
					            'config'.
					            '--local'.
					            each key.
					            each value } ].
	commands := commands copyWith:
		            (self gitCommandFor: aRepository arguments: #( 'config' '--local' '--unset' 'extensions.worktreeConfig' )).
	isPartial := self isPartialClone: aRepository.
	isPartial ifTrue: [ commands := commands copyWith: (self gitCommandBringingFilesOf: 'HEAD' in: aRepository) ].
	MCPCommandError
		signalErrorCode: #RepositoryWorktreeConfigUnsupported
		message: (String streamContents: [ :stream |
					 stream << self refusalPrefix
					 <<
					 'the clone has extensions.worktreeConfig, as git sparse-checkout sets it, and the libgit2 of this image opens no such clone. Move the settings of this worktree to the configuration of the clone, where they hold for all its worktrees'.
					 isPartial ifTrue: [
						 stream
						 << ', and have git bring the contents of files that this partial clone left on its remote, which the image reads too' ].
					 stream << '. Then attach again. Run:'.
					 commands do: [ :each |
							 stream
								 lf;
								 << each ] ])
		details: (self requestedDetails copy
				 at: #commands put: commands;
				 yourself)
]

{ #category : 'private - creating' }
MCPCreateRepositoryCommand >> takePackagesOfSourceDirectoryOf: aRepository [
	"HEAD does not say which packages the source directory holds, so register those found there, read in the format it declares, in place of any other. A source directory that is not there yet leaves the packages as they are."

	| packagesFound sourceDirectory |
	sourceDirectory := self repositorySourceDirectoryFor: aRepository.
	sourceDirectory isDirectory ifFalse: [ ^ self ].
	packagesFound := self withoutLeavingFiletreeMarkerIn: sourceDirectory do: [
			                 (self sourceRepositoryFor: aRepository writer: (self sourceWriterClassFor: aRepository))
				                 packageDescriptionsFromReadableFileNames collect: [ :each | each first asString ] ].
	self setPackageNames: packagesFound on: aRepository
]

{ #category : 'accessing' }
MCPCreateRepositoryCommand >> uncommittedProjectFile [
	"What attach, given no subdirectory, did with the .project of a checkout whose HEAD holds none: #read when it took the project from it, #unread when the file did not parse. nil otherwise."

	^ uncommittedProjectFile
]

{ #category : 'accessing' }
MCPCreateRepositoryCommand >> unregisteredRepository [
	"A repository at the location that nothing registers, to ask something of the checkout."

	^ self unregisteredRepositoryAt: location asFileReference
]

{ #category : 'private - creating' }
MCPCreateRepositoryCommand >> unregisteredRepositoryAt: aLocation [

	^ MCPAttachedRepository new
		  name: name;
		  location: aLocation;
		  yourself
]

{ #category : 'private - signaling' }
MCPCreateRepositoryCommand >> worktreeSettingsOf: aRepository [
	"The settings git keeps for this worktree alone, as name -> value."

	| result |
	result := self runGitArguments: #( 'config' '--worktree' '--list' ) in: aRepository.
	(result at: #status) = 0 ifFalse: [ ^ #(  ) ].
	^ ((result at: #output) lines reject: [ :each | each isEmpty ]) collect: [ :each | (each copyUpTo: $=) -> (each copyAfter: $=) ]
]
