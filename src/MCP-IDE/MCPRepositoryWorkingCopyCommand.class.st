"
The steps that read or write the checkout's files, which repository_change_list, repository_change_discard, repository_reload, repository_export and repository_commit take.

It writes packages, reads the bytes of the files export may write, answers which registered packages a path belongs to, compares the image's packages with the files, and reads what git sees in the checkout, or left out of it. Every path counts from the checkout root, its segments joined with a slash.

Like MCPRepositoryCommand it is abstract and runs nothing itself: those tools call its steps on an instance, and MCPReloadRepositoryCommand, MCPCommitRepositoryCommand and MCPExportRepositoryCommand inherit them.
"
Class {
	#name : 'MCPRepositoryWorkingCopyCommand',
	#superclass : 'MCPRepositoryCommand',
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'testing' }
MCPRepositoryWorkingCopyCommand class >> isAbstract [

	^ self = MCPRepositoryWorkingCopyCommand
]

{ #category : 'files' }
MCPRepositoryWorkingCopyCommand >> alsoUncommittedFrom: uncommittedPaths written: written deleted: deleted [
	"What git sees besides what export wrote or deleted, in full: every uncommitted path but those export names and those under a directory it names."

	^ uncommittedPaths reject: [ :path |
			  (deleted includes: path) or: [
				  written anySatisfy: [ :each | path = each or: [ (each endsWith: '/') and: [ path beginsWith: each ] ] ] ] ]
]

{ #category : 'discarding' }
MCPRepositoryWorkingCopyCommand >> assertRepositoryCleanAfterDiscard: aRepository [

	| remainingPackageNames remainingPaths |
	remainingPaths := self modifiedPathsFromGitStatusIn: aRepository.
	remainingPackageNames := self changedPackageNamesForRepository: aRepository modifiedPaths: remainingPaths.
	(remainingPackageNames isEmpty and: [ remainingPaths isEmpty ]) ifFalse: [
			MCPCommandError
				signalErrorCode: 'RepositoryDiscardIncomplete'
				message: (self remainingAfterDiscardMessageFor: aRepository paths: remainingPaths)
				details: {
						(#remainingPackageNames -> remainingPackageNames).
						(#remainingPaths -> remainingPaths) } asDictionary ]
]

{ #category : 'private - diff' }
MCPRepositoryWorkingCopyCommand >> byteForGitEscape: aCharacter [

	^ {
		  ($a -> 7).
		  ($b -> 8).
		  ($t -> 9).
		  ($n -> 10).
		  ($v -> 11).
		  ($f -> 12).
		  ($r -> 13) } asDictionary at: aCharacter ifAbsent: [ aCharacter asInteger ]
]

{ #category : 'private - tonel order' }
MCPRepositoryWorkingCopyCommand >> bytes: beforeBytes differOnlyInMethodOrderFrom: afterBytes [
	"Both are read as UTF-8, which Tonel writes; bytes that are not UTF-8 are never taken for the same file."

	| after before |
	beforeBytes = afterBytes ifTrue: [ ^ false ].
	before := [ beforeBytes utf8Decoded ]
		          on: Error
		          do: [ ^ false ].
	after := [ afterBytes utf8Decoded ]
		         on: Error
		         do: [ ^ false ].
	^ self tonelMethodOrderEquivalent: before to: after
]

{ #category : 'private - line endings' }
MCPRepositoryWorkingCopyCommand >> bytes: written endingLinesLike: files [
	"Written with carriage returns before its line feeds when most of the files have them, and without when not. Bytes that mix the two are left as they are: the writer took some of them from a source."

	| withCarriageReturns withLineFeeds |
	withLineFeeds := self withLineFeeds: written.
	withCarriageReturns := self withCarriageReturns: withLineFeeds.
	(written = withLineFeeds or: [ written = withCarriageReturns ]) ifFalse: [ ^ written ].
	^ (files count: [ :each | self endsLinesWithCarriageReturns: each ]) * 2 > files size
		  ifTrue: [ withCarriageReturns ]
		  ifFalse: [ withLineFeeds ]
]

{ #category : 'private - tonel order' }
MCPRepositoryWorkingCopyCommand >> bytes: written inMethodOrderOf: before [
	"The written bytes of a Tonel file with its methods in the order of the former ones; as they are when either cannot be read."

	| former |
	written = before ifTrue: [ ^ written ].
	former := (self tonelFileFrom: before) ifNil: [ ^ written ].
	^ (self tonelFileFrom: written) ifNil: [ written ] ifNotNil: [ :file | (file contentsInOrderOf: former) utf8Encoded ]
]

{ #category : 'private - files' }
MCPRepositoryWorkingCopyCommand >> bytesByPathOf: files in: aRepository [

	| bytes |
	bytes := Dictionary new.
	files do: [ :each | bytes at: (self pathFromRoot: each in: aRepository) put: (self bytesOf: each) ].
	^ bytes
]

{ #category : 'private - files' }
MCPRepositoryWorkingCopyCommand >> bytesOf: aFileReference [

	^ aFileReference binaryReadStreamDo: [ :stream | stream upToEnd ]
]

{ #category : 'diff' }
MCPRepositoryWorkingCopyCommand >> changedPackageNamesForRepository: aRepository modifiedPaths: paths [
	"The packages Iceberg marks and those the paths belong to."

	^ self sortedStringsFrom: (self imageModifiedPackageNamesFor: aRepository) , (self packageNamesForPaths: paths in: aRepository)
]

{ #category : 'files' }
MCPRepositoryWorkingCopyCommand >> deletedPathsFrom: before to: after [

	^ self sortedStringsFrom: (before keys reject: [ :each | after includesKey: each ])
]

{ #category : 'private - files' }
MCPRepositoryWorkingCopyCommand >> directoriesOf: packages in: aRepository [
	"The directory export writes each package to."

	| writerClass |
	writerClass := self sourceWriterClassFor: aRepository.
	^ packages collect: [ :each | self directoryOfPackage: each in: aRepository writer: writerClass ]
]

{ #category : 'private - line endings' }
MCPRepositoryWorkingCopyCommand >> endsLinesWithCarriageReturns: bytes [
	"Whether most of the lines end with a carriage return and a line feed."

	| carriageReturns |
	(bytes includes: 13) ifFalse: [ ^ false ].
	carriageReturns := bytes size - (self withLineFeeds: bytes) size.
	^ carriageReturns * 2 > (bytes occurrencesOf: 10)
]

{ #category : 'files' }
MCPRepositoryWorkingCopyCommand >> existingDirectoryPathsOf: packages in: aRepository [

	^ ((self directoriesOf: packages in: aRepository)
		   select: [ :each | each isDirectory ]
		   thenCollect: [ :each | self pathFromRoot: each in: aRepository ]) asSet
]

{ #category : 'export' }
MCPRepositoryWorkingCopyCommand >> exportLoadedPackagesFrom: aRepository [
	"Write .project and each loaded package, and the source directory's .properties, which says their format, when there is one. The files of the registered packages the image lacks are left as they are."

	| loadedPackages sourceDirectory writerClass |
	writerClass := self sourceWriterClassFor: aRepository.
	self exportProjectFileFor: aRepository.
	sourceDirectory := self repositorySourceDirectoryFor: aRepository.
	sourceDirectory ensureCreateDirectory.
	loadedPackages := aRepository workingCopy loadedPackages.
	loadedPackages ifEmpty: [ ^ self ].
	self exportPropertiesFileFor: aRepository.
	loadedPackages do: [ :package | self exportPackage: package in: aRepository through: writerClass ].
	self keepWhatTheFilesHoldOf: aRepository
]

{ #category : 'private - export' }
MCPRepositoryWorkingCopyCommand >> exportPackage: anIcePackage in: aRepository through: aWriterClass [
	"Iceberg's internal store writes the package where the checkout keeps it, in
	the format the writer stands for and at the version the checkout pins: a
	Tonel checkout gets Tonel files, a filetree one a Name.package directory."

	self
		exportSnapshot: anIcePackage mcPackage snapshot
		of: anIcePackage
		in: aRepository
		through: aWriterClass
]

{ #category : 'private - export' }
MCPRepositoryWorkingCopyCommand >> exportSnapshot: aSnapshot of: anIcePackage in: aRepository through: aWriterClass [

	| mcPackage |
	mcPackage := anIcePackage mcPackage.
	self
		fileOut: (MCVersion package: mcPackage info: (IceMCVersionInfo package: mcPackage message: '') snapshot: aSnapshot)
		in: aRepository
		through: aWriterClass
]

{ #category : 'diff' }
MCPRepositoryWorkingCopyCommand >> gitPathsFrom: aBlock ifFailed: failureBlock [
	"The paths aBlock reads from git. When git fails, failureBlock gets the warning that says so: a caller that still has something else to answer never lets that failure read as no path at all."

	^ aBlock
		  on: MCPCommandError
		  do: [ :error |
				  failureBlock value: (String streamContents: [ :stream |
						   stream << 'Git failed in this checkout, so what it holds uncommitted is unknown: ' << error mcpMessageText ]) ]
]

{ #category : 'private - diff' }
MCPRepositoryWorkingCopyCommand >> gitStatusLinesFor: aRepository [

	| output |
	output := (self
		           runGitArguments: #( 'status' '--porcelain=v1' )
		           in: aRepository
		           ifFailed: [ :gitResult | self signalGitCommandFailed: gitResult action: 'status' ]) at: #output.
	^ output lines
]

{ #category : 'diff' }
MCPRepositoryWorkingCopyCommand >> imageDifferingPackageNamesFor: aRepository [
	"The packages whose contents in the image differ from the checkout's files. When the files cannot be read at all, Iceberg's marks are all there is to answer with."

	| candidates directory writerClass |
	candidates := self packagesThatMayDifferFromFilesOf: aRepository.
	candidates ifEmpty: [ ^ #(  ) ].
	directory := self sourceDirectoryAtHeadOf: aRepository.
	^ self withoutLeavingFiletreeMarkerIn: directory do: [
			  | sourceRepository |
			  sourceRepository := [
				                      writerClass := self sourceWriterClassFor: aRepository.
				                      self sourceRepositoryFor: aRepository writer: writerClass at: directory ]
				                      on: Error
				                      do: [ ^ self imageModifiedPackageNamesFor: aRepository ].
			  self sortedStringsFrom: (candidates
					   select: [ :each | self package: each differsIn: sourceRepository writer: writerClass ]
					   thenCollect: [ :each | each name ]) ]
]

{ #category : 'private - diff' }
MCPRepositoryWorkingCopyCommand >> imageModifiedPackageNamesFor: aRepository [

	^ self sortedStringsFrom: (aRepository modifiedPackages collect: [ :each | each name ])
]

{ #category : 'testing' }
MCPRepositoryWorkingCopyCommand >> isSparse: aRepository [
	"Whether the checkout leaves out directories that HEAD holds."

	| gitResult |
	gitResult := self runGitArguments: #( 'config' '--type=bool' '--get' 'core.sparseCheckout' ) in: aRepository.
	^ (gitResult at: #status) = 0 and: [ (gitResult at: #output) trimBoth = 'true' ]
]

{ #category : 'private - tonel order' }
MCPRepositoryWorkingCopyCommand >> isTonelMethodOrderFile: aFileReference [

	^ #( '.class.st' '.trait.st' '.extension.st' ) anySatisfy: [ :each | aFileReference basename endsWith: each ]
]

{ #category : 'private - tonel order' }
MCPRepositoryWorkingCopyCommand >> isTonelMethodStartAt: anIndex in: lines [

	| line nextLine |
	anIndex >= lines size ifTrue: [ ^ false ].
	line := lines at: anIndex.
	(line beginsWith: '{ #category') ifFalse: [ ^ false ].
	nextLine := lines at: anIndex + 1.
	^ nextLine includesSubstring: ' >> '
]

{ #category : 'sparse checkout' }
MCPRepositoryWorkingCopyCommand >> leftOutPathsOf: aRepository [
	"The files that a sparse checkout is not to have on disk, for git to take as HEAD has them. git marks them with an S. One that was written since is among them."

	| output |
	(self isSparse: aRepository) ifFalse: [ ^ #(  ) ].
	output := (self
		           runGitArguments: #( '-c' 'core.quotePath=false' 'ls-files' '-t' )
		           in: aRepository
		           ifFailed: [ :gitResult | self signalGitCommandFailed: gitResult action: 'ls-files' ]) at: #output.
	^ (output lines select: [ :each | each beginsWith: 'S ' ] thenCollect: [ :each | self unquotedGitPath: (each allButFirst: 2) ])
		  asSet
]

{ #category : 'diff' }
MCPRepositoryWorkingCopyCommand >> modifiedPathsFromGitStatusIn: aRepository [

	^ self sortedStringsFrom: ((self gitStatusLinesFor: aRepository)
			   collect: [ :line | self pathFromGitStatusLine: line ]
			   thenSelect: [ :path | path isNotEmpty ])
]

{ #category : 'private - line endings' }
MCPRepositoryWorkingCopyCommand >> neighboursOf: aPath in: aSnapshot [
	"The files of aPath's directory, or every file when it has none."

	| directory neighbours |
	directory := aPath copyUpToLast: $/.
	neighbours := OrderedCollection new.
	aSnapshot keysAndValuesDo: [ :path :bytes | (path copyUpToLast: $/) = directory ifTrue: [ neighbours add: bytes ] ].
	^ neighbours ifEmpty: [ aSnapshot values ]
]

{ #category : 'private - diff' }
MCPRepositoryWorkingCopyCommand >> package: anIcePackage differsIn: sourceRepository writer: aWriterClass [
	"Answer whether the image holds anIcePackage otherwise than the checkout's files do. A package the files lack differs, and so does one that cannot be read or compared: nothing showed it equal."

	<ignoreChanelCleaners: #( ChanelRemoveUnecesaryNotCleaner )>
	^ [
		  (self versionIn: sourceRepository for: anIcePackage writer: aWriterClass)
			  ifNil: [ true ]
			  ifNotNil: [ :version |
			  ((self snapshotOf: anIcePackage namedAs: version snapshot) patchRelativeToBase: version snapshot) isEmpty not ] ]
		  on: Error
		  do: [ true ]
]

{ #category : 'private - paths' }
MCPRepositoryWorkingCopyCommand >> packageDirectoryPathsFor: aRepository [
	"The directory of each package the repository registers, loaded or not, as a path from the checkout root, by package name. The format the checkout declares names the directory."

	| packages paths writerClass |
	paths := Dictionary new.
	packages := aRepository workingCopy packages.
	packages ifEmpty: [ ^ paths ].
	writerClass := self sourceWriterClassFor: aRepository.
	packages do: [ :each |
			paths
				at: each name asString
				put: (self pathFromRoot: (self directoryOfPackage: each in: aRepository writer: writerClass) in: aRepository) ].
	^ paths
]

{ #category : 'private - paths' }
MCPRepositoryWorkingCopyCommand >> packageNamesForPath: aPath among: packageDirectories in: aRepository [
	"The packages aPath belongs to, given each registered package's directory from the checkout root; packageNamesForPaths:in: says when it does."

	| names |
	names := OrderedCollection new.
	packageDirectories keysAndValuesDo: [ :name :directory |
			((self path: aPath isOrLiesUnder: directory) or: [ self path: aPath foldsExistingDirectory: directory in: aRepository ])
				ifTrue: [ names add: name ] ].
	^ names
]

{ #category : 'paths' }
MCPRepositoryWorkingCopyCommand >> packageNamesForPaths: paths in: aRepository [
	"The packages the repository registers, loaded or not, that the paths belong to, sorted. A path belongs to a package when it is the package's directory, with or without a trailing slash, or lies under it. A path ending in a slash that holds package directories, as git folds a wholly untracked tree, belongs to each package whose directory lies under it and exists. A directory's name is never read as a package's: a path that belongs to no package stays a path."

	| directories |
	paths ifEmpty: [ ^ #(  ) ].
	directories := self packageDirectoryPathsFor: aRepository.
	^ self sortedStringsFrom: (paths flatCollect: [ :each | self packageNamesForPath: each among: directories in: aRepository ])
]

{ #category : 'private - diff' }
MCPRepositoryWorkingCopyCommand >> packagesEditedInFilesOf: aRepository [
	"The loaded packages with a file that git sees changed. None when git fails."

	| names |
	names := self
		         packageNamesForPaths:
		         (self gitPathsFrom: [ self modifiedPathsFromGitStatusIn: aRepository ] ifFailed: [ :warning | #(  ) ])
		         in: aRepository.
	^ aRepository workingCopy loadedPackages select: [ :each | names includes: each name asString ]
]

{ #category : 'private - diff' }
MCPRepositoryWorkingCopyCommand >> packagesThatMayDifferFromFilesOf: aRepository [
	"Iceberg marks what differs from the commit the image refers to, a mark staying over an edit undone. The files hold that commit, but for what git sees changed in them: the image may lack such an edit, and nothing marks its package. All the packages may differ when git moved HEAD away from that commit, since the files then hold another. When git fails, the marks are all there is."

	| edited marked |
	(self referenceCommitLagsHeadIn: aRepository) ifTrue: [ ^ self loadedPackagesAtHeadOf: aRepository ].
	marked := aRepository modifiedPackages.
	edited := self packagesEditedInFilesOf: aRepository.
	^ aRepository workingCopy loadedPackages select: [ :each | (marked includes: each) or: [ edited includes: each ] ]
]

{ #category : 'private - paths' }
MCPRepositoryWorkingCopyCommand >> path: aPath foldsExistingDirectory: aDirectoryPath in: aRepository [
	"Git names a wholly untracked tree by its top directory and a trailing slash; such a path holds every package directory under it that exists."

	^ (aPath endsWith: '/') and: [
		  (aDirectoryPath beginsWith: aPath) and: [ (aRepository location asFileReference resolveString: aDirectoryPath) isDirectory ] ]
]

{ #category : 'private - paths' }
MCPRepositoryWorkingCopyCommand >> path: aPath isOrLiesUnder: aDirectoryPath [

	^ aPath = aDirectoryPath or: [ aPath beginsWith: aDirectoryPath , '/' ]
]

{ #category : 'private - diff' }
MCPRepositoryWorkingCopyCommand >> pathFromGitStatusLine: aLine [

	| arrow path |
	aLine size < 4 ifTrue: [ ^ '' ].
	path := (aLine allButFirst: 3) trimBoth.
	arrow := path findString: ' -> '.
	arrow isZero ifFalse: [ path := (path allButFirst: arrow + 3) trimBoth ].
	^ self unquotedGitPath: path
]

{ #category : 'private - paths' }
MCPRepositoryWorkingCopyCommand >> pathFromRoot: aFileReference in: aRepository [
	"The path of aFileReference from the checkout root, the repository's location, which attach and create require to be the Git root: its segments joined with a slash on every platform, as git writes a path."

	^ '/' join: (aFileReference path relativeTo: aRepository location asFileReference path) segments
]

{ #category : 'private - paths' }
MCPRepositoryWorkingCopyCommand >> pathsOutsidePackages: paths in: aRepository [
	"The paths that belong to no package the repository registers, as packageNamesForPaths:in: reads them."

	| directories |
	directories := self packageDirectoryPathsFor: aRepository.
	^ paths select: [ :each | (self packageNamesForPath: each among: directories in: aRepository) isEmpty ]
]

{ #category : 'private - discarding' }
MCPRepositoryWorkingCopyCommand >> remainingAfterDiscardMessageFor: aRepository paths: remainingPaths [
	"Discard reverts the image and writes no file, so what git sees changed in the checkout stays: name each path, marking those git does not track. Name also the packages Iceberg still marks modified, which those paths need not cover."

	| markedPackageNames |
	markedPackageNames := self imageModifiedPackageNamesFor: aRepository.
	^ String streamContents: [ :stream |
			  stream << 'Repository changes remain after discard:'.
			  remainingPaths ifNotEmpty: [
					  | untrackedPaths |
					  untrackedPaths := self untrackedPathsFromGitStatusIn: aRepository.
					  stream << ' '.
					  remainingPaths
						  do: [ :each |
								  stream << each.
								  (untrackedPaths includes: each) ifTrue: [ stream << ' (untracked)' ] ]
						  separatedBy: [ stream << ', ' ].
					  stream
					  <<
					  '. Discard reverts the image and leaves the checkout''s files as they are; it does not restore a changed file or delete an untracked one.' ].
			  markedPackageNames ifNotEmpty: [ stream << ' Iceberg still marks ' << (', ' join: markedPackageNames) << ' as modified.' ] ]
]

{ #category : 'line endings' }
MCPRepositoryWorkingCopyCommand >> restoreLineEndingsOf: files in: aRepository fromSnapshot: before [
	"The files are those export may have written, as it left them. The writers end each line as the system does, not as the checkout does. Give each file the writer changed the line ends it had, or its bytes when nothing else changed. A new file ends its lines as most files of its directory do, or else as most of those export may write, and with line feeds when there is none. What git is configured to do does not count: it compares a file after its own conversion, so the line ends the files already have are always right."

	| location |
	location := aRepository location asFileReference.
	files keysAndValuesDo: [ :path :written |
			| held kept |
			held := before at: path ifAbsent: [ nil ].
			written = held ifFalse: [
					kept := held ifNil: [ self bytes: written endingLinesLike: (self neighboursOf: path in: before) ] ifNotNil: [
							        (self withLineFeeds: written) = (self withLineFeeds: held)
								        ifTrue: [ held ]
								        ifFalse: [ self bytes: written endingLinesLike: { held } ] ].
					kept = written ifFalse: [ self write: kept to: (location resolveString: path) ] ] ]
]

{ #category : 'tonel order' }
MCPRepositoryWorkingCopyCommand >> restoreMethodOrderIn: aRepository fromSnapshot: aSnapshot [
	"The writer sorts the methods of a Tonel file. Put those of each file the snapshot has back in the order they had there."

	| location |
	location := aRepository location asFileReference.
	aSnapshot keysAndValuesDo: [ :path :before |
			| file |
			file := location resolveString: path.
			((self isTonelMethodOrderFile: file) and: [ file isFile ]) ifTrue: [
					| kept written |
					written := self bytesOf: file.
					kept := self bytes: written inMethodOrderOf: before.
					kept = written ifFalse: [ self write: kept to: file ] ] ]
]

{ #category : 'tonel order' }
MCPRepositoryWorkingCopyCommand >> restoreOrderOnlyTonelChurnFor: aRepository fromSnapshot: aSnapshot [
	"Write back whole, from the snapshot, each Tonel class or extension file the writer changed only by putting its methods in another order, and answer their paths from the checkout root."

	| location restored |
	restored := OrderedCollection new.
	location := aRepository location asFileReference.
	aSnapshot keysAndValuesDo: [ :path :beforeBytes |
			| file |
			file := location resolveString: path.
			((self isTonelMethodOrderFile: file) and: [
				 file isFile and: [ self bytes: beforeBytes differOnlyInMethodOrderFrom: (self bytesOf: file) ] ]) ifTrue: [
					self write: beforeBytes to: file.
					restored add: path ] ].
	^ self sortedStringsFrom: restored
]

{ #category : 'files' }
MCPRepositoryWorkingCopyCommand >> restoreWhatExportOnlyRewrote: files in: aRepository fromSnapshot: aSnapshot [
	"Put back what the writers changed in the files though the image did not: how lines end, then the order of methods, also in a file that holds a change."

	self
		restoreLineEndingsOf: files in: aRepository fromSnapshot: aSnapshot;
		restoreOrderOnlyTonelChurnFor: aRepository fromSnapshot: aSnapshot;
		restoreMethodOrderIn: aRepository
		fromSnapshot: (aSnapshot associationsSelect: [ :each | (files at: each key ifAbsent: [ each value ]) ~= each value ])
]

{ #category : 'files' }
MCPRepositoryWorkingCopyCommand >> snapshotFilesFor: aRepository packages: packages [
	"The bytes of every file an export of these packages may write, by path from the checkout root: every file under each package's directory, every file directly in the source directory, and .project. Only export runs between this reading and the next, so what differs between them is what it wrote."

	| files projectFile sourceDirectory |
	files := OrderedCollection new.
	(self directoriesOf: packages in: aRepository) do: [ :each | each isDirectory ifTrue: [ files addAll: each allFiles ] ].
	sourceDirectory := self repositorySourceDirectoryFor: aRepository.
	sourceDirectory isDirectory ifTrue: [ files addAll: sourceDirectory files ].
	projectFile := aRepository location asFileReference / '.project'.
	projectFile isFile ifTrue: [ files add: projectFile ].
	^ self bytesByPathOf: files in: aRepository
]

{ #category : 'private - tonel order' }
MCPRepositoryWorkingCopyCommand >> tonelFileFrom: bytes [
	"nil when the bytes are not UTF-8, or no Tonel file."

	^ MCPTonelFile fromString: ([ bytes utf8Decoded ]
			   on: Error
			   do: [ ^ nil ])
]

{ #category : 'private - tonel order' }
MCPRepositoryWorkingCopyCommand >> tonelMethodOrderEquivalent: beforeContents to: afterContents [

	^ (self tonelMethodOrderSignatureFor: beforeContents) = (self tonelMethodOrderSignatureFor: afterContents)
]

{ #category : 'private - tonel order' }
MCPRepositoryWorkingCopyCommand >> tonelMethodOrderSignatureFor: contents [

	| chunks currentChunk lines normalizedContents preamble |
	normalizedContents := contents withLineEndings: String lf.
	lines := OrderedCollection new.
	normalizedContents linesDo: [ :line | lines add: line ].
	preamble := WriteStream on: String new.
	chunks := OrderedCollection new.
	1 to: lines size do: [ :index |
			| line |
			line := lines at: index.
			(self isTonelMethodStartAt: index in: lines)
				ifTrue: [
						currentChunk ifNotNil: [ chunks add: currentChunk contents trimBoth ].
						currentChunk := WriteStream on: String new.
						currentChunk
							nextPutAll: line;
							nextPut: Character lf ]
				ifFalse: [
						currentChunk
							ifNil: [
									preamble
										nextPutAll: line;
										nextPut: Character lf ]
							ifNotNil: [
									currentChunk
										nextPutAll: line;
										nextPut: Character lf ] ] ].
	currentChunk ifNotNil: [ chunks add: currentChunk contents trimBoth ].
	^ {
		  (#preamble -> preamble contents trimBoth).
		  (#methods -> chunks asArray sort) } asDictionary
]

{ #category : 'diff' }
MCPRepositoryWorkingCopyCommand >> uncommittedPathsIn: aRepository [
	"Every path git sees changed or untracked in the checkout, file by file: what repository_commit would take."

	| output |
	output := (self
		           runGitArguments: #( '-c' 'core.quotePath=false' 'status' '--porcelain=v1' '--untracked-files=all' )
		           in: aRepository
		           ifFailed: [ :gitResult | self signalGitCommandFailed: gitResult action: 'status' ]) at: #output.
	^ self sortedStringsFrom:
		  (output lines collect: [ :line | self pathFromGitStatusLine: line ] thenSelect: [ :path | path isNotEmpty ])
]

{ #category : 'export' }
MCPRepositoryWorkingCopyCommand >> unloadedPackageNamesOf: aRepository [
	"The packages the repository registers and the image does not hold, sorted. Export leaves their files as they are."

	^ self sortedStringsFrom: (aRepository workingCopy packages reject: [ :each | each isLoaded ] thenCollect: [ :each | each name ])
]

{ #category : 'private - diff' }
MCPRepositoryWorkingCopyCommand >> unquotedGitPath: aString [
	"Git writes between double quotes a path that holds a double quote, a backslash, a control character or, in a status, a space, with C escapes, and each byte outside ASCII as an octal escape unless core.quotePath is false."

	| bytes index |
	(aString size >= 2 and: [ aString first = $" and: [ aString last = $" ] ]) ifFalse: [ ^ aString ].
	bytes := WriteStream on: ByteArray new.
	index := 2.
	[ index < aString size ] whileTrue: [
			| character |
			character := aString at: index.
			index := character = $\
				         ifFalse: [
						         bytes nextPutAll: character asString utf8Encoded.
						         index + 1 ]
				         ifTrue: [
						         (aString at: index + 1) isDigit
							         ifTrue: [
									         bytes nextPut:
										         ((aString copyFrom: index + 1 to: index + 3) inject: 0 into: [ :sum :digit | sum * 8 + digit digitValue ]).
									         index + 4 ]
							         ifFalse: [
									         bytes nextPut: (self byteForGitEscape: (aString at: index + 1)).
									         index + 2 ] ] ].
	^ bytes contents utf8Decoded
]

{ #category : 'diff' }
MCPRepositoryWorkingCopyCommand >> untrackedPathsFromGitStatusIn: aRepository [
	"The paths git status marks untracked, named as modifiedPathsFromGitStatusIn: names them: a wholly untracked tree by its top directory and a trailing slash."

	^ self sortedStringsFrom: ((self gitStatusLinesFor: aRepository)
			   select: [ :line | line beginsWith: '?? ' ]
			   thenCollect: [ :line | self pathFromGitStatusLine: line ])
]

{ #category : 'private - line endings' }
MCPRepositoryWorkingCopyCommand >> withCarriageReturns: bytes [
	"The bytes, which hold none before a line feed, with one before each."

	^ ByteArray new: bytes size + (bytes occurrencesOf: 10) streamContents: [ :stream |
			  bytes do: [ :byte |
					  byte = 10 ifTrue: [ stream nextPut: 13 ].
					  stream nextPut: byte ] ]
]

{ #category : 'private - line endings' }
MCPRepositoryWorkingCopyCommand >> withLineFeeds: bytes [
	"The bytes without the carriage returns that stand before a line feed."

	(bytes includes: 13) ifFalse: [ ^ bytes ].
	^ ByteArray new: bytes size streamContents: [ :stream |
			  bytes withIndexDo: [ :byte :index |
				  (byte = 13 and: [ index < bytes size and: [ (bytes at: index + 1) = 10 ] ]) ifFalse: [ stream nextPut: byte ] ] ]
]

{ #category : 'private - files' }
MCPRepositoryWorkingCopyCommand >> write: bytes to: aFileReference [
	"The file is deleted first: a write stream on an existing file would keep whatever a shorter contents leaves past its end."

	aFileReference ensureDelete.
	aFileReference binaryWriteStreamDo: [ :stream | stream nextPutAll: bytes ]
]

{ #category : 'files' }
MCPRepositoryWorkingCopyCommand >> writtenPathsFrom: before to: after newDirectories: directoryPaths [
	"Each file created or changed between the two readings. A package directory that did not exist before is named once, with a trailing slash, as git names an untracked directory; in one that existed, files are named one by one, which a filetree package, a file per method, needs."

	| written |
	written := OrderedCollection new.
	directoryPaths do: [ :each | written add: each , '/' ].
	after keysAndValuesDo: [ :path :bytes |
			((directoryPaths anySatisfy: [ :each | path beginsWith: each , '/' ]) or: [ (before at: path ifAbsent: [ nil ]) = bytes ])
				ifFalse: [ written add: path ] ].
	^ self sortedStringsFrom: written
]
