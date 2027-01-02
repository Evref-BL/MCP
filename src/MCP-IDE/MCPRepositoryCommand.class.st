"
Iceberg and git steps on a registered repository: reading its source format, loading its packages from the checkout's files, adopting a commit as the working copy's reference, registering and removing packages, reading the packages its baselines declare, setting its source directory, and running git in its checkout. Each step takes the repository it acts on.

It is abstract: it runs no operation of its own, so it leaves execute to its subclasses. The repository tools call its steps on an instance, and the operations long enough to be objects of their own, which create, reload or commit a repository, are its subclasses and run with execute.
"
Class {
	#name : 'MCPRepositoryCommand',
	#superclass : 'MCPCommand',
	#classVars : [
		'BaseCommitIds',
		'CheckoutProperties',
		'ExportedSnapshots'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'private - iceberg state' }
MCPRepositoryCommand class >> baseCommitIds [
	"By repository, the id of the commit its packages in the image were built from or last loaded from, where that is known and not the commit the image refers to."

	^ BaseCommitIds ifNil: [ BaseCommitIds := WeakIdentityKeyDictionary new ]
]

{ #category : 'private - source format' }
MCPRepositoryCommand class >> checkoutProperties [
	"What each repository's properties were given from its checkout, by those properties. While they still say that, nothing else gave the repository a format, and the checkout can be read again."

	^ CheckoutProperties ifNil: [ CheckoutProperties := WeakIdentityKeyDictionary new ]
]

{ #category : 'private - iceberg state' }
MCPRepositoryCommand class >> exportedSnapshots [
	"By repository, the id of the commit the image referred to at its last export, with what exportedSnapshotsOf: answers. An image saved keeps them with the commit it refers to."

	^ ExportedSnapshots ifNil: [ ExportedSnapshots := WeakIdentityKeyDictionary new ]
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
	"Make headCommit the working copy's reference, and mark the loaded packages whose image differs from it, as Iceberg does: Iceberg commits and diffs only what it marks, so a mark clears only where the image holds what the commit holds. What was exported of a package that stays marked may not be committed yet, and is kept. So is all that was exported when the image was built from another commit: that is what tells its own changes from the others."

	| exported markedNames workingCopy |
	workingCopy := aRepository workingCopy.
	exported := self exportedSnapshotsOf: aRepository.
	(self refersTo: headCommit in: aRepository) ifFalse: [ self moveReferenceOf: aRepository to: headCommit ].
	workingCopy forceCalculateDirtyPackages.
	(self baseCommitIdOf: aRepository) ifNotNil: [
			self keepExportedSnapshots: exported of: aRepository.
			^ (MCPExportRepositoryCommand repository: aRepository) acceptFiles ].
	exported ifEmpty: [ ^ self ].
	markedNames := aRepository modifiedPackages collect: [ :each | each name asString ].
	self
		keepExportedSnapshots: (exported associations select: [ :each | markedNames includes: each key ]) asDictionary
		of: aRepository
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

{ #category : 'iceberg state' }
MCPRepositoryCommand >> baseCommitIdOf: aRepository [
	"The id of the commit its packages in the image were built from, or last loaded from as a whole, or nil when nothing says it. An image is built from a commit of Pharo, and a checkout of Pharo is most often at another."

	^ self class baseCommitIds at: aRepository ifAbsent: [
			  | commitId |
			  commitId := SystemVersion current commitHash.
			  (commitId isEmptyOrNil or: [ (self holdsTheSystem: aRepository) not ]) ifFalse: [ commitId asString ] ]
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

{ #category : 'private - iceberg state' }
MCPRepositoryCommand >> commitIdRegisteredBy: aRepository [
	"The id of the commit the image took the packages of a repository from: the one noted for it, or the one a registration with no checkout refers to. It is nil when neither says any."

	| commit |
	^ self class baseCommitIds at: aRepository ifAbsent: [
			  commit := aRepository workingCopy referenceCommit.
			  (commit isUnknownCommit and: [ commit id isEmptyOrNil not ]) ifTrue: [ commit id asString ] ]
]

{ #category : 'private - class names' }
MCPRepositoryCommand >> currentClassNamesIn: filesSnapshot [
	"The name that the class of a method gives itself, by the method's definition, for each method that the files give another. A class that the files define has the name they give it, whatever the image knows by that name."

	| defined names |
	names := IdentityDictionary new.
	defined := filesSnapshot definitions select: [ :each | each isClassDefinition ] thenCollect: [ :each | each className ].
	filesSnapshot definitions do: [ :each |
			(each isMethodDefinition and: [ (defined includes: each className) not ]) ifTrue: [
				(self currentNameOfClassNamed: each className) ifNotNil: [ :name | names at: each put: name ] ] ].
	^ names
]

{ #category : 'private - class names' }
MCPRepositoryCommand >> currentNameOfClassNamed: aName [
	"The name its class gives itself, when the image also knows that class as aName, or nil. Pharo keeps the old name of a class it renamed this way, for the code that still uses it."

	| class |
	class := self class environment at: aName ifAbsent: [ ^ nil ].
	(class isClass and: [ class name ~= aName ]) ifFalse: [ ^ nil ].
	^ class name
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> declaredSourceFormatFor: aRepository [
	"The format id the checkout writes in its .properties, or nil when it names
	none and when the repository cannot be asked at all."

	^ [ aRepository properties at: #format ]
		  on: Error
		  do: [ nil ]
]

{ #category : 'private - class names' }
MCPRepositoryCommand >> definition: aMethodDefinition inClassNamed: aName [
	"The definition may be the image's own, so a copy takes the name."

	^ aMethodDefinition copy
		  instVarNamed: #className put: aName;
		  instVarNamed: #sortKey put: nil;
		  yourself
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> definitionsAbsentFrom: expectedSnapshot inPackage: aPackage [
	"What the image holds of the package and the files do not define. A definition is known by what it defines, its description, as Monticello's patches know it: a class definition's hash disagrees with its equality when the image and the files order its variables differently."

	| expectedDescriptions |
	expectedDescriptions := expectedSnapshot definitions collect: [ :each | each description ] as: Set.
	^ (self snapshot: aPackage snapshot namedAs: expectedSnapshot) definitions reject: [ :definition |
		  expectedDescriptions includes: definition description ]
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

{ #category : 'iceberg state' }
MCPRepositoryCommand >> exportedSnapshotsOf: aRepository [
	"What the image last exported of each package that differed from the commit it refers to, by package name: the files hold this rather than what the commit does. None once the image refers to another commit that adoptHeadCommit:for: did not give it."

	| kept |
	kept := self class exportedSnapshots at: aRepository ifAbsent: [ ^ Dictionary new ].
	^ kept key = (self commitIdFrom: (self referenceCommitFor: aRepository))
		  ifTrue: [ kept value ]
		  ifFalse: [ Dictionary new ]
]

{ #category : 'private - export' }
MCPRepositoryCommand >> file: aFileReference says: contents [
	"Whether the file parses to what contents says, in whatever layout. A file that does not parse says nothing."

	aFileReference exists ifFalse: [ ^ false ].
	^ [ (STON fromString: aFileReference contents) = (STON fromString: contents asByteArray utf8Decoded) ]
		  on: Error
		  do: [ false ]
]

{ #category : 'private - class names' }
MCPRepositoryCommand >> formerClassNamesIn: filesSnapshot [
	"The class name of each method that the files define under another name than its class gives itself, by the description that the image has of the method. A method that the files define under both names has the class's own."

	| current described names |
	names := Dictionary new.
	current := self currentClassNamesIn: filesSnapshot.
	current ifEmpty: [ ^ names ].
	described := filesSnapshot definitions collect: [ :each | each description ] as: Set.
	current keysAndValuesDo: [ :definition :name |
			| description |
			description := {
				               name.
				               definition selector.
				               definition classIsMeta }.
			(described includes: description) ifFalse: [ names at: description put: definition className ] ].
	^ names
]

{ #category : 'private - git' }
MCPRepositoryCommand >> gitCommandBringingFilesOf: aCommitName in: aRepository [
	"The comparison with the empty tree reads every file of the commit, so git brings the missing ones, all in one request."

	^ self gitCommandFor: aRepository arguments: {
			  'diff'.
			  '--shortstat'.
			  '4b825dc642cb6eb9a060e54bf8d69288fbee4904'.
			  aCommitName }
]

{ #category : 'private - git' }
MCPRepositoryCommand >> gitCommandFor: aRepository arguments: arguments [
	"A command to answer, for any shell to run: its quotes are those that all of them read, and only where one is needed."

	^ String streamContents: [ :stream |
			  stream << 'git'.
			  {
				  '-C'.
				  (aRepository mcpLocationString copyReplaceAll: '\' with: '/') } , arguments do: [ :each |
					  stream space.
					  (each isNotEmpty and: [ each allSatisfy: [ :character | character isAlphaNumeric or: [ '-_./:' includes: character ] ] ])
						  ifTrue: [ stream << each ]
						  ifFalse: [ stream << $" << each << $" ] ] ]
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> holdsTheSystem: aRepository [
	"Whether the repository registers the packages the image itself is made of, as a checkout of Pharo does."

	^ (self sortedStringsFrom: aRepository workingCopy packageNames) includes: Object package name asString
]

{ #category : 'private - git' }
MCPRepositoryCommand >> isError: anError ofAFileLeftOnTheRemoteOf: aRepository [
	"Whether anError says that the clone lacks an object that a partial clone may have left on its remote."

	^ (anError messageText asString includesSubstring: 'no match for id') and: [ self isPartialClone: aRepository ]
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> isMetacelloSpec: aProjectSpec from: aDirectory [
	"Whether the project comes from aDirectory, however its URL writes the path."

	^ aProjectSpec repositoryDescriptions anySatisfy: [ :each |
			  (#( 'tonel://' 'filetree://' ) anySatisfy: [ :scheme | each beginsWith: scheme ]) and: [
				  ((each copyAfter: $:) allButFirst: 2) asFileReference = aDirectory ] ]
]

{ #category : 'private - git' }
MCPRepositoryCommand >> isPartialClone: aRepository [
	"Whether git left objects of the clone on a remote, as git clone --filter has it do."

	| result |
	result := self runGitArguments: #( 'config' '--get-regexp' '^remote[.].*[.]promisor$' ) in: aRepository.
	^ (result at: #status) = 0 and: [ (result at: #output) lines anySatisfy: [ :each | each trimBoth endsWith: 'true' ] ]
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> keepBaseCommitId: aCommitId of: aRepository [

	self class baseCommitIds at: aRepository put: aCommitId
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> keepExportedSnapshots: snapshots of: aRepository [

	self class exportedSnapshots at: aRepository put: (self commitIdFrom: (self referenceCommitFor: aRepository)) -> snapshots
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> keepWhatTheFilesHoldOf: aRepository [
	"The files now hold what the image does: they were written from it, or loaded into it. Keep the contents of the packages that differ from the commit the image refers to; before the first commit, that is all of them."

	| snapshots workingCopy |
	workingCopy := aRepository workingCopy.
	snapshots := Dictionary new.
	((MCPIcebergCommitInfo isNoCommit: workingCopy referenceCommit)
		 ifTrue: [ workingCopy loadedPackages ]
		 ifFalse: [ aRepository modifiedPackages ]) do: [ :each |
		snapshots at: each name asString put: (MCPackage named: each name) snapshot ].
	self keepExportedSnapshots: snapshots of: aRepository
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
	versions do: [ :version | loader updatePackage: version package withSnapshot: (self snapshotToLoadFrom: version snapshot) ].
	loader load.
	self unloadDefinitionsAbsentFromLoadedVersions: versions.
	versions do: [ :version | version workingCopy loaded: version ].
	^ absent
]

{ #category : 'private - iceberg state' }
MCPRepositoryCommand >> loadedPackageNamesOf: aRepository [

	^ self sortedStringsFrom: (aRepository workingCopy loadedPackages collect: [ :each | each name ])
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> loadedPackagesAtHeadOf: aRepository [
	"The packages the image has of those the repository registers, and of those it will register once it takes HEAD. What reads or loads the files as HEAD left them takes all of these: an older version of a package HEAD brings would otherwise be written over it."

	^ aRepository workingCopy loadedPackages asArray , (self loadedPackagesHeadAddsTo: aRepository)
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> loadedPackagesHeadAddsTo: aRepository [
	"The packages the image has that taking HEAD registers with the repository. None while the image refers to HEAD."

	| registeredNames |
	(self referenceCommitLagsHeadIn: aRepository) ifFalse: [ ^ #(  ) ].
	registeredNames := self sortedStringsFrom: aRepository workingCopy packageNames.
	^ ((self packageNamesOf: aRepository at: aRepository headCommit) asArray sort
		   reject: [ :each | registeredNames includes: each ]
		   thenCollect: [ :each | IcePackage named: each asSymbol repository: aRepository ]) select: [ :each | each isLoaded ]
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> metacelloUrlOf: aDirectory in: aRepository [

	| path scheme |
	scheme := (self sourceWriterClassFor: aRepository) id = #filetree
		          ifTrue: [ 'filetree://' ]
		          ifFalse: [ 'tonel://' ].
	path := aDirectory pathString copyReplaceAll: aDirectory fileSystem delimiter asString with: '/'.
	^ scheme , path
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> moveReferenceOf: aRepository to: headCommit [
	"Iceberg reads the source directory and the packages of a repository from the commit it refers to alone. A source directory other than the one the commit's .project names was given to the repository, and stays. In a merge Iceberg refers to several commits, and only it says what comes of them. It ignores a commit whose id is the one it refers to, even when it knows no more than that id, so it first refers to none."

	| givenDirectory names workingCopy |
	workingCopy := aRepository workingCopy.
	workingCopy referenceCommit isCollection ifTrue: [ ^ workingCopy referenceCommit: headCommit ].
	names := self packageNamesOf: aRepository at: headCommit.
	givenDirectory := (self readsTheSourceDirectoryOfItsCommit: aRepository) ifFalse: [ aRepository subdirectory ].
	workingCopy referenceCommit isUnknownCommit ifTrue: [ workingCopy referenceCommit: (IceNoCommit repository: aRepository) ].
	workingCopy referenceCommit: headCommit.
	givenDirectory ifNotNil: [ :directory | self setSubdirectory: directory on: aRepository ].
	self setPackageNames: names on: aRepository
]

{ #category : 'packages' }
MCPRepositoryCommand >> namesOfDefinitions: definitions [
	"The classes, traits and methods, sorted: a method as Class>>selector, a class-side one as Class class>>selector. A method of a class named goes with it, unnamed."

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

{ #category : 'iceberg state' }
MCPRepositoryCommand >> packageNamesOf: aRepository at: headCommit [
	"The packages the repository registers once it refers to headCommit: those headCommit holds, with the packages added to the repository since the commit it refers to, and without those removed from it since."

	| committedNames names registeredNames workingCopy |
	workingCopy := aRepository workingCopy.
	registeredNames := self sortedStringsFrom: workingCopy packageNames.
	committedNames := workingCopy referenceCommit isCollection
		                  ifTrue: [ #(  ) ]
		                  ifFalse: [ self packageNamesIn: workingCopy referenceCommit under: aRepository subdirectoryPath ].
	names := (self packageNamesIn: headCommit under: (self sourceDirectoryPathOf: aRepository at: headCommit)) asSet.
	names removeAllFoundIn: (committedNames reject: [ :each | registeredNames includes: each ]).
	names addAll: (registeredNames reject: [ :each | committedNames includes: each ]).
	^ names
]

{ #category : 'iceberg state' }
MCPRepositoryCommand >> readBaseCommitOf: aRepository from: registrations [
	"An image lists the projects it was built with, such as Spec and NewTools, as registrations that have no checkout and refer to the commit it took. The one the clone holds is where the image's packages come from, unless the image loaded them from another commit since, which takeAsBase:of: noted."

	registrations do: [ :each |
			(self commitIdRegisteredBy: each) ifNotNil: [ :id |
				(aRepository lookupCommit: id) isUnknownCommit ifFalse: [ ^ self keepBaseCommitId: id of: aRepository ] ] ]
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
MCPRepositoryCommand >> refersTo: aCommit in: aRepository [
	"Whether the image refers to aCommit and can read it. An image lists the projects it was built with at a commit known by its id alone: the id may be the one of aCommit, and the image reads nothing from it."

	| referenceCommit |
	referenceCommit := self referenceCommitFor: aRepository.
	(self commit: referenceCommit equals: aCommit) ifFalse: [ ^ false ].
	^ referenceCommit isNil or: [ referenceCommit isCollection or: [ referenceCommit isUnknownCommit not or: [ aCommit isUnknownCommit ] ] ]
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> registerBaselineNamed: aName from: aUrl [
	"An older Metacello merges what register is given with what the project had, so that goes first."

	Metacello registry
		baseline: aName;
		unregister.
	Metacello new
		baseline: aName;
		repository: aUrl;
		register
]

{ #category : 'private - loading' }
MCPRepositoryCommand >> registerInMetacelloBaselinesOf: aRepository [
	"The image now holds what the files of an attached checkout do. Metacello still has the project from where it was loaded, and a load that keeps the version it has, or that reads another group from there, would put that version back over the checkout's. So have it read the project from the checkout."

	| directory names |
	aRepository mcpIsAttached ifFalse: [ ^ self ].
	directory := self repositorySourceDirectoryFor: aRepository.
	names := aRepository workingCopy loadedPackages
		         select: [ :each | each isMetacelloBaseline ]
		         thenCollect: [ :each | each name asString ].
	MetacelloProjectRegistration registry registrations asArray
		select: [ :each |
			(names includes: each projectSpec className asString) and: [ (self isMetacelloSpec: each projectSpec from: directory) not ] ]
		thenDo: [ :each | self registerBaselineNamed: each baseName from: (self metacelloUrlOf: directory in: aRepository) ]
]

{ #category : 'packages' }
MCPRepositoryCommand >> removePackageNamed: aPackageName from: aRepository [
	"Drop the package from the repository, leaving it loaded in the image, and answer whether the repository registered it."

	(aRepository workingCopy packageNamed: aPackageName ifAbsent: [ ^ false ]) remove.
	^ true
]

{ #category : 'private - iceberg state' }
MCPRepositoryCommand >> replaceBaseCommitIdOf: aRepository with: aCommitId [
	"Without a base, the commit the image refers to says enough."

	(self baseCommitIdOf: aRepository) ifNil: [ ^ self ].
	self keepBaseCommitId: aCommitId of: aRepository.
	self keepExportedSnapshots: Dictionary new of: aRepository
]

{ #category : 'private - iceberg state' }
MCPRepositoryCommand >> repositoriesSharingPackagesWith: aRepository [
	"The other registered repositories that list a package of aRepository, with a checkout or without. One that cannot be read is left out."

	| managedNames |
	managedNames := self sortedStringsFrom: aRepository workingCopy packageNames.
	^ IceRepository repositories select: [ :each |
			  each ~~ aRepository and: [
					  [ each workingCopy packageNames anySatisfy: [ :packageName | managedNames includes: packageName asString ] ]
						  on: Error
						  do: [ false ] ] ]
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
	"Run git in the checkout, and answer the status it exits with and what it wrote. Only a status of zero makes that an answer of git: a caller never takes the output of a failure as one."

	| shell |
	shell := MCPShell current.
	^ shell resultOf: (String streamContents: [ :stream |
				   stream << 'git -C ' << (shell quote: aRepository mcpLocationString).
				   arguments do: [ :argument | stream << ' ' << (shell quote: argument asString) ] ])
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

{ #category : 'private - signaling' }
MCPRepositoryCommand >> signalMissingFilesOf: aRepository [

	| commands commitNames |
	commitNames := { 'HEAD' }.
	(self baseCommitIdOf: aRepository) ifNotNil: [ :id | commitNames := commitNames copyWith: id ].
	commands := commitNames collect: [ :each | self gitCommandBringingFilesOf: each in: aRepository ].
	MCPCommandError
		signalErrorCode: #RepositoryPartialClone
		message: (String streamContents: [ :stream |
					 stream << 'Repository ' << aRepository name
					 <<
					 ' is a partial clone: git leaves the contents of files on the remote until a git command needs them, and the image reads only what the clone has. Have git bring them, then call again. Run:'.
					 commands do: [ :each |
							 stream
								 lf;
								 << each ] ])
		details: {
				(#repository -> aRepository name).
				(#commands -> commands) } asDictionary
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

{ #category : 'private - class names' }
MCPRepositoryCommand >> snapshot: aSnapshot namedAs: filesSnapshot [
	"What the image holds of a package, with the class of each method named as the files name it. The image knows a class it renamed by both names, and gives the method the new one: compared as it is, or written, the method would be another than that of the files, though nothing changed it."

	| names |
	names := self formerClassNamesIn: filesSnapshot.
	names ifEmpty: [ ^ aSnapshot ].
	^ MCSnapshot fromDefinitions: (aSnapshot definitions collect: [ :each |
			   names at: each description ifPresent: [ :name | self definition: each inClassNamed: name ] ifAbsent: [ each ] ])
]

{ #category : 'private - class names' }
MCPRepositoryCommand >> snapshotOf: anIcePackage namedAs: filesSnapshot [
	"What the image holds of the package, as snapshot:namedAs: names it."

	^ self snapshot: (MCPackage named: anIcePackage name) snapshot namedAs: filesSnapshot
]

{ #category : 'private - class names' }
MCPRepositoryCommand >> snapshotToLoadFrom: filesSnapshot [
	"What the files hold of a package, with the class of each method named as it names itself. Monticello takes a method the files give a class under its former name for another than the one the image has. It would load the first, then remove the second, which is the same method. Of a method that the files define under both names, the one under the class's own is loaded."

	| current former |
	current := self currentClassNamesIn: filesSnapshot.
	current ifEmpty: [ ^ filesSnapshot ].
	former := self formerClassNamesIn: filesSnapshot.
	^ MCSnapshot fromDefinitions: (Array streamContents: [ :stream |
				   filesSnapshot definitions do: [ :each |
						   current
							   at: each
							   ifPresent: [ :name |
									   | renamed |
									   renamed := self definition: each inClassNamed: name.
									   (former includesKey: renamed description) ifTrue: [ stream nextPut: renamed ] ]
							   ifAbsent: [ stream nextPut: each ] ] ])
]

{ #category : 'converting' }
MCPRepositoryCommand >> sortedStringsFrom: aCollection [

	^ (aCollection collect: [ :each | each asString ] as: Set) asArray sort
]

{ #category : 'private - paths' }
MCPRepositoryCommand >> sourceDirectoryAtHeadOf: aRepository [
	"The source directory in the checkout as HEAD left it."

	(self referenceCommitLagsHeadIn: aRepository) ifFalse: [ ^ self repositorySourceDirectoryFor: aRepository ].
	^ aRepository location asFileReference resolve: (self sourceDirectoryPathOf: aRepository at: aRepository headCommit)
]

{ #category : 'private - paths' }
MCPRepositoryCommand >> sourceDirectoryPathOf: aRepository at: headCommit [
	"The source directory once the repository refers to headCommit, as a relative path: the one headCommit names, unless the repository was given another. An empty name is the root of the checkout."

	(aRepository workingCopy referenceCommit isCollection or: [ (self readsTheSourceDirectoryOfItsCommit: aRepository) not ])
		ifTrue: [ ^ aRepository subdirectoryPath ].
	^ RelativePath withAll: (Path from: headCommit project sourceDirectory) segments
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

	^ self sourceRepositoryFor: aRepository writer: aWriterClass at: (self repositorySourceDirectoryFor: aRepository)
]

{ #category : 'private - source format' }
MCPRepositoryCommand >> sourceRepositoryFor: aRepository writer: aWriterClass at: aDirectory [

	| readerClass |
	readerClass := (self sourceRepositoryClassForWriter: aWriterClass) ifNil: [
		               self signalUnsupportedSourceFormat: aWriterClass id for: aRepository ].
	^ readerClass new
		  directory: aDirectory;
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

{ #category : 'iceberg state' }
MCPRepositoryCommand >> takeAsBase: aCommit of: aRepository [
	"The image now holds the packages as aCommit does: they were all loaded from it. What it exported before no longer counts."

	self tellOtherRepositoriesOf: aRepository thatPackages: (self loadedPackagesAtHeadOf: aRepository) cameFrom: aCommit.
	self replaceBaseCommitIdOf: aRepository with: (self commitIdFrom: aCommit)
]

{ #category : 'private - iceberg state' }
MCPRepositoryCommand >> tellOtherRepositoriesOf: aRepository thatPackages: loadedPackages cameFrom: aCommit [
	"One that cannot be read, such as a clone that left files on its remote, keeps the base it has: aRepository is loaded all the same."

	| commitId names |
	commitId := self commitIdFrom: aCommit.
	names := loadedPackages collect: [ :each | each name asString ].
	(self repositoriesSharingPackagesWith: aRepository) do: [ :each |
			[ self tellRepository: each thatPackagesNamed: names cameFrom: commitId ]
				on: Error
				do: [ :error | error return: nil ] ]
]

{ #category : 'private - iceberg state' }
MCPRepositoryCommand >> tellRepository: aRepository thatPackagesNamed: names cameFrom: aCommitId [
	"The commit becomes the base of another worktree, and of a registration that a later attach reads the base from, when the image loaded all it has of their packages. One that has a package more keeps its base: the image still holds that package as the base does, and the newer commit would make its older code look like a change. Such a checkout only learns which changes of HEAD the image has."

	| isWhole |
	isWhole := names includesAll: (self loadedPackageNamesOf: aRepository).
	aRepository mcpHasCheckout ifFalse: [
			isWhole ifTrue: [ self keepBaseCommitId: aCommitId of: aRepository ].
			^ self ].
	(self baseCommitIdOf: aRepository) ifNil: [ ^ self ].
	(isWhole and: [ (aRepository lookupCommit: aCommitId) isUnknownCommit not ])
		ifTrue: [ self replaceBaseCommitIdOf: aRepository with: aCommitId ]
		ifFalse: [ (MCPExportSinceBaseCommand repository: aRepository) acceptWhatHeadBrought ]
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

{ #category : 'private - signaling' }
MCPRepositoryCommand >> valueOf: aBlock reading: repositoryBlock [
	"Evaluate aBlock, which reads the repository that repositoryBlock answers. git brings what a partial clone left on its remote when a command needs it, and libgit2 does not, so say how to bring it."

	^ aBlock
		  on: LGitAbstractError , NotFound
		  do: [ :error |
				  | repository |
				  repository := repositoryBlock value.
				  (self isError: error ofAFileLeftOnTheRemoteOf: repository) ifTrue: [ self signalMissingFilesOf: repository ].
				  error pass ]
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
