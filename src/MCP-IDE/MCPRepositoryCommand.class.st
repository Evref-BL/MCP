"
Iceberg and git steps on a registered repository: reading its source format, loading its packages from the checkout's files, adopting a commit as the working copy's reference, registering and removing packages, reading the packages its baselines declare, setting its source directory, and running git in its checkout. Each step takes the repository it acts on.

It is abstract: it runs no operation of its own, so it leaves execute to its subclasses. The repository tools call its steps on an instance, and the operations long enough to be objects of their own, which create or commit a repository, are its subclasses and run with execute.
"
Class {
	#name : 'MCPRepositoryCommand',
	#superclass : 'MCPCommand',
	#classVars : [
		'CheckoutProperties'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'private - source format' }
MCPRepositoryCommand class >> checkoutProperties [
	"What each repository's properties were given from its checkout, by those properties. While they still say that, nothing else gave the repository a format, and the checkout can be read again."

	^ CheckoutProperties ifNil: [ CheckoutProperties := WeakIdentityKeyDictionary new ]
]

{ #category : 'testing' }
MCPRepositoryCommand class >> isAbstract [

	^ self = MCPRepositoryCommand
]

{ #category : 'packages' }
MCPRepositoryCommand >> addPackageNamed: aPackageName to: aRepository [
	"Register the package with the repository unless it already is, and answer whether this added it."

	((self sortedStringsFrom: aRepository workingCopy packageNames) includes: aPackageName) ifTrue: [ ^ false ].
	aRepository workingCopy addPackageNamed: aPackageName.
	^ true
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> adoptHeadCommit: headCommit for: aRepository [
	"Make headCommit the working copy's reference, and mark the loaded packages whose image differs from it, as Iceberg does: Iceberg commits and diffs only what it marks, so a mark clears only where the image holds what the commit holds."

	| workingCopy |
	workingCopy := aRepository workingCopy.
	(self commit: workingCopy referenceCommit equals: headCommit) ifFalse: [ self moveReferenceOf: aRepository to: headCommit ].
	workingCopy forceCalculateDirtyPackages
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> adoptUncommittedPropertiesOf: aRepository [
	"Iceberg reads the format from the .properties of the commit the image refers to, in the source directory of that commit. When the commit has none, it guesses, and guesses FileTree when there is no .project either, as in a repository whose only commit holds a README. A guess, or what the commit says of another source directory, gives way to the checkout. That is read at every call, since a file not committed yet can still change. A format the image was given in another way stays."

	| committed properties |
	properties := aRepository properties.
	committed := aRepository workingCopy referenceCommit properties.
	(committed isUnborn not and: [ self readsTheSourceDirectoryOfItsCommit: aRepository ]) ifTrue: [
			(self areFromTheCheckout: properties) ifTrue: [ aRepository workingCopy refreshRepositoryProperties ].
			^ self ].
	(properties = committed asBornProperties or: [ self areFromTheCheckout: properties ]) ifFalse: [ ^ self ].
	properties properties: (self checkoutPropertiesOf: aRepository committed: committed).
	self class checkoutProperties at: properties put: properties properties copy
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> areFromTheCheckout: someProperties [
	"Whether they say what they were given from the checkout, and nothing the image was given since."

	^ (self class checkoutProperties at: someProperties ifAbsent: [ ^ false ]) = someProperties properties
]

{ #category : 'testing' }
MCPRepositoryCommand >> checkoutOf: aRepository holdsPackageNamed: aPackageName [
	"Whether the checkout's source directory has a directory for the registered package, named as the format the checkout declares names it. When that cannot be read, nothing shows the package is missing."

	aRepository location ifNil: [ ^ false ].
	^ [
		  (self
			   directoryOfPackage: (aRepository workingCopy packageNamed: aPackageName)
			   in: aRepository
			   writer: (self sourceWriterClassFor: aRepository)) isDirectory ]
		  on: Error
		  do: [ true ]
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> checkoutPropertiesOf: aRepository committed: committedProperties [
	"The .properties in the source directory, whole, else what the commit says of the source directory it had. A format neither the file nor the packages there say is the commit's, or the one Iceberg gives a new project."

	| declared |
	declared := self uncommittedPropertiesOf: aRepository.
	declared at: #format ifPresent: [ ^ declared ].
	(declared isEmpty and: [ committedProperties isUnborn not ]) ifTrue: [ declared := committedProperties properties copy ].
	declared at: #format put: ((self sourceFormatOfPackagesIn: aRepository) ifNil: [
				 committedProperties isUnborn
					 ifTrue: [ IceLibgitRepository defaultFileFormat id ]
					 ifFalse: [ committedProperties at: #format ] ]).
	^ declared
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> commit: leftCommit equals: rightCommit [

	leftCommit ifNil: [ ^ rightCommit isNil ].
	rightCommit ifNil: [ ^ false ].
	^ (self commitIdFrom: leftCommit) = (self commitIdFrom: rightCommit)
]

{ #category : 'private - iceberg state' }
MCPRepositoryCommand >> commitIdFrom: aCommit [

	^ MCPIcebergCommitInfo idStringFrom: aCommit
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> declaredSourceFormatFor: aRepository [
	"The format id the checkout writes in its .properties, or nil when it names
	none and when the repository cannot be asked at all."

	^ [ aRepository properties at: #format ]
		  on: Error
		  do: [ nil ]
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> definitionsAbsentFrom: expectedSnapshot inPackage: aPackage [
	"What the image holds of the package and the files do not define. A definition is known by what it defines, its description, as Monticello's patches know it: a class definition's hash disagrees with its equality when the image and the files order its variables differently."

	| expectedDescriptions |
	expectedDescriptions := expectedSnapshot definitions collect: [ :each | each description ] as: Set.
	^ aPackage snapshot definitions reject: [ :definition | expectedDescriptions includes: definition description ]
]

{ #category : 'private - paths' }
MCPRepositoryCommand >> directoryOfPackage: anIcePackage in: aRepository writer: aWriterClass [

	^ (self repositorySourceDirectoryFor: aRepository) / (aWriterClass directoryNameFor: anIcePackage) asString
]

{ #category : 'private - export' }
MCPRepositoryCommand >> exportProjectFileFor: aRepository [
	"Write the project's properties to .project. An unborn project has none to write."

	| project |
	project := aRepository workingCopy project.
	project ifNil: [ ^ self ].
	project isUnborn ifTrue: [ ^ self ].
	self writeFile: aRepository location asFileReference / '.project' saying: project contentsString
]

{ #category : 'private - export' }
MCPRepositoryCommand >> exportPropertiesFileFor: aRepository [
	"Write the format the image declares to the source directory's .properties. Iceberg writes it only when it commits, and a reader that is not Iceberg, such as smalltalkCI, takes a source directory without one for FileTree. An unborn project keeps its sources at the root, where Iceberg's own commit writes it too."

	self
		writeFile: (self repositorySourceDirectoryFor: aRepository) / IceRepositoryProperties propertiesFileName
		saying: aRepository properties contentsString
]

{ #category : 'private - export' }
MCPRepositoryCommand >> file: aFileReference says: contents [
	"Whether the file parses to what contents says, in whatever layout. A file that does not parse says nothing."

	aFileReference exists ifFalse: [ ^ false ].
	^ [ (STON fromString: aFileReference contents) = (STON fromString: contents asByteArray utf8Decoded) ]
		  on: Error
		  do: [ false ]
]

{ #category : 'private - git' }
MCPRepositoryCommand >> gitCommandStringFor: arguments in: aRepository outputFile: outputFile [
	"A command line leaves the image, so a newline in an argument, a commit message's, is a line feed as git expects; a carriage return would leave the message on one line."

	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: 'git -C ';
				  nextPutAll: (self shellQuote: aRepository mcpLocationString).
			  arguments do: [ :argument |
					  stream
						  space;
						  nextPutAll: (self shellQuote: argument asString withUnixLineEndings) ].
			  stream
				  space;
				  nextPut: $>;
				  space;
				  nextPutAll: (self shellQuote: outputFile pathString);
				  space;
				  nextPutAll: '2>&1' ]
]

{ #category : 'loading' }
MCPRepositoryCommand >> loadLoadedPackagesFromDiskIn: aRepository [
	"Load the packages the image has from the checkout's files, and answer the definitions removed because the files do not define them."

	| writerClass |
	writerClass := self sourceWriterClassFor: aRepository.
	^ self withoutLeavingFiletreeMarkerIn: (self repositorySourceDirectoryFor: aRepository) do: [
		  self
			  loadLoadedPackagesFromSource: (self sourceRepositoryFor: aRepository writer: writerClass)
			  in: aRepository
			  writer: writerClass ]
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> loadLoadedPackagesFromSource: sourceRepository in: aRepository writer: aWriterClass [
	"Load the packages the image has from the checkout, adopt its HEAD, and answer the definitions removed because the files do not define them."

	| missing removed versionsByName |
	versionsByName := OrderedDictionary new.
	aRepository workingCopy loadedPackages do: [ :package |
		versionsByName at: package name put: (self versionIn: sourceRepository for: package writer: aWriterClass) ].
	missing := versionsByName associations select: [ :each | each value isNil ] thenCollect: [ :each | each key ].
	missing ifNotEmpty: [ self signalMissingSourceForPackageNames: missing asArray in: aRepository writer: aWriterClass ].
	removed := self loadVersionsReplacingImageChanges: versionsByName values asArray.
	self adoptHeadCommit: aRepository headCommit for: aRepository.
	^ removed
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> loadVersionsReplacingImageChanges: versions [
	"Load the versions over what the image holds, and answer what the image held of their packages and their files do not define, which loading them removes."

	| absent loader |
	versions ifEmpty: [ ^ #(  ) ].
	absent := versions flatCollect: [ :version | self definitionsAbsentFrom: version snapshot inPackage: version package ].
	loader := versions size > 1
		          ifTrue: [ MCMultiPackageLoader new ]
		          ifFalse: [ MCPackageLoader new ].
	versions do: [ :version | loader updatePackage: version package withSnapshot: version snapshot ].
	loader load.
	self unloadDefinitionsAbsentFromLoadedVersions: versions.
	versions do: [ :version | version workingCopy loaded: version ].
	^ absent
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> moveReferenceOf: aRepository to: headCommit [
	"Iceberg reads the source directory and the packages of a repository from the commit it refers to alone. A source directory other than the one the commit's .project names was given to the repository, and stays. So do the packages added to it or removed from it since the commit it referred to; the others are those headCommit holds. In a merge Iceberg refers to several commits, and only it says what comes of them."

	| committedNames givenDirectory names previousCommit registeredNames workingCopy |
	workingCopy := aRepository workingCopy.
	previousCommit := workingCopy referenceCommit.
	previousCommit isCollection ifTrue: [ ^ workingCopy referenceCommit: headCommit ].
	registeredNames := self sortedStringsFrom: workingCopy packageNames.
	committedNames := self packageNamesIn: previousCommit under: aRepository subdirectoryPath.
	givenDirectory := (self readsTheSourceDirectoryOfItsCommit: aRepository) ifFalse: [ aRepository subdirectory ].
	workingCopy referenceCommit: headCommit.
	givenDirectory ifNotNil: [ :directory | self setSubdirectory: directory on: aRepository ].

	names := (self packageNamesIn: headCommit under: aRepository subdirectoryPath) asSet.
	names removeAllFoundIn: (committedNames reject: [ :each | registeredNames includes: each ]).
	names addAll: (registeredNames reject: [ :each | committedNames includes: each ]).
	self setPackageNames: names on: aRepository
]

{ #category : 'private - git' }
MCPRepositoryCommand >> normalizedSystemStatusFrom: anInteger [

	(anInteger isInteger and: [ anInteger > 255 ]) ifTrue: [ ^ anInteger bitShift: -8 ].
	^ anInteger
]

{ #category : 'packages' }
MCPRepositoryCommand >> packageNamesBaselinesDeclareIn: aRepository [
	"The baselines the repository registers and the packages they declare, for any platform or group, read from the checkout's files without running them: a package is declared by the literal name a package: send gives it, or a send of a selector starting with it such as package:with:, in whatever spec for: block or method it sits. When the files cannot be read, they declare nothing."

	| baselines |
	baselines := aRepository workingCopy packages select: [ :each | each isMetacelloBaseline ].
	baselines ifEmpty: [ ^ #(  ) ].
	^ [
		  self withoutLeavingFiletreeMarkerIn: (self repositorySourceDirectoryFor: aRepository) do: [
				  | names sourceRepository writerClass |
				  names := Set new.
				  writerClass := self sourceWriterClassFor: aRepository.
				  sourceRepository := self sourceRepositoryFor: aRepository writer: writerClass.
				  baselines do: [ :baseline |
						  (self versionIn: sourceRepository for: baseline writer: writerClass) ifNotNil: [ :version |
								  names add: baseline name asString.
								  version snapshot definitions do: [ :each |
									  each isMethodDefinition ifTrue: [ names addAll: (self packageNamesDeclaredInMethod: each source) ] ] ] ].
				  names ] ]
		  on: Error
		  do: [ #(  ) ]
]

{ #category : 'private - packages' }
MCPRepositoryCommand >> packageNamesDeclaredInMethod: aSourceString [
	"The literal names the method gives a package: send, or a send of a selector starting with it such as package:with:. A method that does not parse names none."

	| tree |
	tree := OCParser parseMethod: aSourceString onError: [ :message :position | ^ #(  ) ].
	^ tree allChildren
		  select: [ :node |
				  node isMessage and: [
					  (node selector beginsWith: 'package:') and: [
						  node arguments first isLiteralNode and: [ node arguments first value isString ] ] ] ]
		  thenCollect: [ :node | node arguments first value asString ]
]

{ #category : 'packages' }
MCPRepositoryCommand >> packageNamesIn: aCommit under: aSourceDirectoryPath [
	"The names of the packages aCommit holds in that directory. None when it has no such directory, or when it is no commit the clone knows: such a commit has no files, and no writer class either."

	| directory |
	directory := aCommit fileSystem resolve: aSourceDirectoryPath.
	directory exists ifFalse: [ ^ #(  ) ].
	^ directory children
		  select: [ :each | aCommit writerClass isValidPackage: each ]
		  thenCollect: [ :each | (aCommit writerClass packageNameFromDirectory: each) asString ]
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> readsTheSourceDirectoryOfItsCommit: aRepository [
	"Compared by the segments of their paths: ./src and src/ are the directory src, and . is the root, as an empty name is."

	^ (Path from: aRepository workingCopy referenceCommit project sourceDirectory) segments
	  = (Path from: aRepository subdirectory) segments
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> referenceCommitFor: aRepository [

	^ aRepository workingCopy referenceCommit
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> referenceCommitLagsHeadIn: aRepository [
	"Whether git moved HEAD outside the image since the image last took a commit: Iceberg's marks and its discard then compare the image with a commit HEAD no longer is."

	| headCommit |
	headCommit := aRepository headCommit.
	(headCommit isNil or: [ MCPIcebergCommitInfo isNoCommit: headCommit ]) ifTrue: [ ^ false ].
	^ (self commit: (self referenceCommitFor: aRepository) equals: headCommit) not
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> referenceLagOf: aRepository [
	"Says that the image refers to a commit HEAD no longer is, or to none, when the first commit was made with git, and what makes them one again, depending on which holds the other's changes."

	| headId referenceId |
	referenceId := MCPIcebergCommitInfo idStringFrom: (self referenceCommitFor: aRepository).
	headId := MCPIcebergCommitInfo idStringFrom: aRepository headCommit.
	^ String streamContents: [ :stream |
			  stream << 'The image refers to '.
			  referenceId
				  ifEmpty: [ stream << 'no commit' ]
				  ifNotEmpty: [ stream << 'commit ' << (referenceId first: (7 min: referenceId size)) ].
			  stream << ' of repository ' << aRepository name << ', but HEAD is ' << (headId first: (7 min: headId size))
			  <<
			  ': git moved the checkout outside the image. When the image already holds what HEAD holds, as after committing its export with git, repository_head_adopt makes HEAD the commit it refers to; when HEAD brought changes the image lacks, as after a pull, repository_reload loads them.' ]
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> referenceLagWarningsFor: aRepository [
	"A warning that the image refers to a commit HEAD no longer is, or none."

	^ (self referenceCommitLagsHeadIn: aRepository)
		  ifTrue: [ { (self referenceLagOf: aRepository) } ]
		  ifFalse: [ #(  ) ]
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> refuseReferenceBehindHeadOf: aRepository because: aReason [
	"Refuse what would act on the commit the image refers to as if it were HEAD, when git moved HEAD away from it."

	(self referenceCommitLagsHeadIn: aRepository) ifFalse: [ ^ self ].
	MCPCommandError
		signalErrorCode: #RepositoryReferenceBehindHead
		message: (String streamContents: [ :stream | stream << aReason << ' ' << (self referenceLagOf: aRepository) ])
		details: {
				(#repository -> aRepository name).
				(#referenceCommit -> (MCPIcebergCommitInfo idStringFrom: (self referenceCommitFor: aRepository))).
				(#headCommit -> (MCPIcebergCommitInfo idStringFrom: aRepository headCommit)) } asDictionary
]

{ #category : 'packages' }
MCPRepositoryCommand >> removePackageNamed: aPackageName from: aRepository [
	"Drop the package from the repository, leaving it loaded in the image, and answer whether the repository registered it."

	(aRepository workingCopy packageNamed: aPackageName ifAbsent: [ ^ false ]) remove.
	^ true
]

{ #category : 'private - git' }
MCPRepositoryCommand >> repositoryHasGitWorkTree: aRepository [

	| result |
	result := self runGitArguments: #( 'rev-parse' '--is-inside-work-tree' ) in: aRepository.
	^ (result at: #status) = 0 and: [ (result at: #output) trimBoth = 'true' ]
]

{ #category : 'private - export' }
MCPRepositoryCommand >> repositorySourceDirectoryFor: aRepository [

	| location subdirectory |
	location := aRepository location asFileReference.
	subdirectory := aRepository subdirectory.
	subdirectory ifNil: [ ^ location ].
	subdirectory asString isEmpty ifTrue: [ ^ location ].
	^ location / subdirectory asString
]

{ #category : 'private - git' }
MCPRepositoryCommand >> runGitArguments: arguments in: aRepository [

	| command output outputFile status |
	outputFile := FileLocator temp asFileReference
	              / (String streamContents: [ :stream | stream << 'mcp-git-command-' << UUID new asString << '.log' ]).
	command := self gitCommandStringFor: arguments in: aRepository outputFile: outputFile.
	status := self normalizedSystemStatusFrom: (LibC uniqueInstance system: command).
	output := outputFile exists
		          ifTrue: [ outputFile contents ]
		          ifFalse: [ '' ].
	outputFile exists ifTrue: [ outputFile delete ].
	^ {
		  (#status -> status).
		  (#output -> output) } asDictionary
]

{ #category : 'private - git' }
MCPRepositoryCommand >> runGitArguments: arguments in: aRepository ifFailed: failureBlock [

	| result status |
	result := self runGitArguments: arguments in: aRepository.
	status := result at: #status.
	status = 0 ifTrue: [ ^ result ].
	^ failureBlock cull: result
]

{ #category : 'packages' }
MCPRepositoryCommand >> setPackageNames: names on: aRepository [

	(self sortedStringsFrom: aRepository workingCopy packageNames)
		reject: [ :each | names includes: each ]
		thenDo: [ :each | self removePackageNamed: each from: aRepository ].
	names do: [ :each | self addPackageNamed: each to: aRepository ]
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> setSubdirectory: aString on: aRepository [
	"A checkout whose HEAD has no .project file has an unborn project, whatever its history, and an unborn project takes no source directory. Give it one with this directory, as Iceberg does when it creates a repository, and read the properties there. Its packages stay as they are, as they do when a project changes its source directory. The next export writes its .project file."

	aRepository project isUnborn ifFalse: [ ^ aRepository subdirectory: aString ].
	aRepository workingCopy basicSetProject: (IceBasicProject onRepository: aRepository withSourceDirectory: aString).
	aRepository workingCopy refreshRepositoryProperties
]

{ #category : 'private - git' }
MCPRepositoryCommand >> shellQuote: aString [

	| quote |
	quote := Character value: 39.
	^ String streamContents: [ :stream |
			  stream nextPut: quote.
			  aString do: [ :each |
					  each = quote
						  ifTrue: [
								  stream
									  nextPut: quote;
									  nextPut: $";
									  nextPut: quote;
									  nextPut: $";
									  nextPut: quote ]
						  ifFalse: [ stream nextPut: each ] ].
			  stream nextPut: quote ]
]

{ #category : 'private - git' }
MCPRepositoryCommand >> signalGitCommandFailed: gitResult action: actionName [

	| output status |
	status := gitResult at: #status.
	output := (gitResult at: #output) trimBoth.
	output isEmpty ifTrue: [
		output := String streamContents: [ :stream | stream << 'git ' << actionName << ' failed with status ' << status asString ] ].
	MCPCommandError signalErrorCode: actionName , 'GitCommandFailed' message: output details: {
			(#exitStatus -> status).
			(#output -> output) } asDictionary
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> signalMissingSourceForPackageNames: packageNames in: aRepository writer: aWriterClass [

	MCPCommandError
		signalErrorCode: #RepositorySourceMissing
		message: (String streamContents: [ :stream |
					 stream << 'Repository ' << aRepository name << ' has no source on disk for ' << (', ' join: packageNames)
					 << '. Reloading would drop what the image holds without restoring anything in its place.' ])
		details: {
				(#repository -> aRepository name).
				(#packages -> packageNames).
				(#format -> aWriterClass id asString) } asDictionary
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> signalUnsupportedSourceFormat: formatId for: aRepository [

	MCPCommandError
		signalErrorCode: #RepositorySourceFormatUnsupported
		message: (String streamContents: [ :stream |
					 stream << 'Repository ' << aRepository name << ' keeps its source as ' << formatId asString
					 << ', which this neither reads nor writes.' ])
		details: {
				(#repository -> aRepository name).
				(#format -> formatId asString).
				(#supportedFormats -> self supportedSourceFormatIds) } asDictionary
]

{ #category : 'converting' }
MCPRepositoryCommand >> sortedStringsFrom: aCollection [

	^ (aCollection collect: [ :each | each asString ] as: Set) asArray sort
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> sourceFormatOfPackagesIn: aRepository [
	"The id of the format of the packages in the source directory, or nil when it holds none."

	| directories sourceDirectory |
	sourceDirectory := self repositorySourceDirectoryFor: aRepository.
	sourceDirectory isDirectory ifFalse: [ ^ nil ].
	directories := sourceDirectory directories.
	(directories anySatisfy: [ :each | each basename endsWith: '.package' ]) ifTrue: [ ^ IceLibgitFiletreeWriter id ].
	^ (directories anySatisfy: [ :each | (each / 'package.st') exists ]) ifTrue: [ IceLibgitTonelWriter id ]
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> sourceRepositoryClassForWriter: aWriterClass [
	"Monticello reads each format with its own repository class, and Iceberg has
	no reader that answers Monticello versions, so the pairing is made here. A
	writer nothing here reads back answers nil."

	aWriterClass id = #tonel ifTrue: [ ^ TonelRepository ].
	aWriterClass id = #filetree ifTrue: [ ^ MCFileTreeRepository ].
	^ nil
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> sourceRepositoryFor: aRepository writer: aWriterClass [

	| readerClass |
	readerClass := (self sourceRepositoryClassForWriter: aWriterClass) ifNil: [
		               self signalUnsupportedSourceFormat: aWriterClass id for: aRepository ].
	^ readerClass new
		  directory: (self repositorySourceDirectoryFor: aRepository);
		  yourself
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> sourceWriterClassFor: aRepository [
	"Iceberg names the writer for the format the checkout declares, and picks its
	own default when the checkout declares none. It cannot answer for a format no
	writer implements, and that is the one case reported here by name."

	^ [
		  self adoptUncommittedPropertiesOf: aRepository.
		  aRepository properties writerClass ]
		  on: Error
		  do: [
				  (self declaredSourceFormatFor: aRepository)
					  ifNil: [ IceLibgitTonelWriter ]
					  ifNotNil: [ :formatId | self signalUnsupportedSourceFormat: formatId for: aRepository ] ]
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> supportedSourceFormatIds [
	"Every format Iceberg writes and this reads back, asked of Iceberg rather than
	listed here, so a format it gains is either supported or named in a refusal."

	^ (TIceRepositoryWriter users
		   select: [ :each | (self sourceRepositoryClassForWriter: each) isNotNil ]
		   thenCollect: [ :each | each id asString ]) asArray sort
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> uncommittedPropertiesOf: aRepository [
	"What the .properties in the checkout's source directory says, or nothing when it is missing or cannot be read."

	| properties |
	properties := [
		              IceRepositoryProperties readPropertiesFrom:
			              (self repositorySourceDirectoryFor: aRepository) / IceRepositoryProperties propertiesFileName ]
		              on: Error
		              do: [ nil ].
	^ properties isDictionary
		  ifTrue: [ properties ]
		  ifFalse: [ Dictionary new ]
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> unloadDefinitionsAbsentFromLoadedVersions: versions [

	| loader staleDefinitions |
	staleDefinitions := OrderedCollection new.
	versions do: [ :version | staleDefinitions addAll: (self definitionsAbsentFrom: version snapshot inPackage: version package) ].
	staleDefinitions ifEmpty: [ ^ self ].
	loader := MCPackageLoader new.
	staleDefinitions do: [ :definition | loader removeDefinition: definition ].
	loader load
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> versionIn: sourceRepository for: anIcePackage writer: aWriterClass [
	"Each format names the package's directory its own way, and every Monticello
	directory repository reads a version from that name. The checkout answers nil
	when it does not hold the package."

	| directoryName |
	directoryName := (aWriterClass directoryNameFor: anIcePackage) asString.
	^ (sourceRepository directory / directoryName) exists ifTrue: [ sourceRepository versionFromFileNamed: directoryName ]
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> withoutLeavingFiletreeMarkerIn: aDirectory do: aBlock [
	"Monticello's filetree reader writes a .filetree configuration file into any
	directory that has none, even when it only reads. Iceberg keeps that file
	inside each package rather than at the root of the checkout, so reading the
	source must not leave one behind."

	| marker existed |
	marker := aDirectory / '.filetree'.
	existed := marker exists.
	^ aBlock ensure: [ existed ifFalse: [ marker ensureDelete ] ]
]

{ #category : 'private - export' }
MCPRepositoryCommand >> writeFile: aFileReference saying: contents [
	"Iceberg writes STON in its own layout. A file that says the same in another keeps its bytes, so a commit carries no change nobody made."

	(self file: aFileReference says: contents) ifTrue: [ ^ self ].
	"A write stream on an existing file starts at its beginning and keeps whatever a shorter contents leaves past its end."
	aFileReference ensureDelete.
	aFileReference binaryWriteStreamDo: [ :stream | stream nextPutAll: contents ]
]
