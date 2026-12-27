"
The Metacello adapter of an MCPAttachedRepository.

I read the packages of my project version from the commit it names, in Git's objects. The checkout keeps its branch, its files and its uncommitted changes, whatever version a load names. When that version is not the one the checkout is at, I signal MCPCheckoutLeftInPlace, since the image and the checkout then differ.

	(repository metacelloAdapter: 'v1.0.0') packageNamed: 'Zoo-Core'
"
Class {
	#name : 'MCPAttachedRepositoryMetacelloAdapter',
	#superclass : 'IceMetacelloRepositoryAdapter',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'accessing' }
MCPAttachedRepositoryMetacelloAdapter >> commit [
	"The commit my project version names: a branch, a tag or a commit id."

	^ (self repository commitishNamed: projectVersion) commit
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> directoriesIn: aDirectory holding: aName at: aCommit [

	(self directoryOf: aName in: aDirectory at: aCommit) exists ifTrue: [ ^ { aDirectory } ].
	^ aDirectory directories flatCollect: [ :each | self directoriesIn: each holding: aName at: aCommit ]
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> directoryOf: aName in: aSourceDirectory at: aCommit [
	"The directory of the package, in the format aSourceDirectory declares."

	^ aSourceDirectory / ((self propertiesOf: aSourceDirectory at: aCommit) writerClass directoryNameFor:
		   (IcePackage named: aName repository: self repository)) asString
]

{ #category : 'fetching' }
MCPAttachedRepositoryMetacelloAdapter >> fetchPackageNamed: aString [
	"Nothing to fetch: the version is read from its commit when it is loaded. A version the clone does not have fails here, before anything is loaded."

	self commit
]

{ #category : 'accessing' }
MCPAttachedRepositoryMetacelloAdapter >> loadPackageNamed: aName intoLoader: aLoader [

	| version |
	version := self packageNamed: aName.
	self warnThatTheCheckoutStays.
	aLoader addVersion: version.
	^ {
		  version.
		  self }
]

{ #category : 'accessing' }
MCPAttachedRepositoryMetacelloAdapter >> packageNamed: aName [
	"Defined here too for the Pharo versions whose Iceberg adapter has no such method."

	^ (self versionOfPackageNamed: aName) ifNil: [ NotFound signal: (self reasonForMissing: aName) ]
]

{ #category : 'accessing' }
MCPAttachedRepositoryMetacelloAdapter >> packageNamed: aName ifPresent: presentBlock ifAbsent: absentBlock [

	^ (self versionOfPackageNamed: aName) ifNil: [ absentBlock value ] ifNotNil: [ :version | presentBlock value: version ]
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> propertiesOf: aSourceDirectory at: aCommit [

	^ IceRepositoryProperties fromFileReferenceDirectory: aSourceDirectory commitish: aCommit
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> readerOf: aName at: aCommit in: aSourceDirectory [
	"Iceberg's reader of the package's version at aCommit, reading it in aSourceDirectory. Given its version, the reader looks in the source directory of the repository first, which aCommit may not have."

	| reader |
	reader := (self propertiesOf: aSourceDirectory at: aCommit) readerClass on: aCommit libgitCommit.
	[ reader iceVersion: (aCommit versionFor: (IcePackage named: aName repository: self repository)) ]
		on: IceMissingRepositoryEntry
		do: [ :missing | "The directory given next is the one to read." missing return ].
	^ reader
		  packageDirectory: ((self directoryOf: aName in: aSourceDirectory at: aCommit) path relativeTo: Path root) pathString;
		  yourself
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> reasonForMissing: aName [
	"Any package but the baseline is asked for because a baseline lists it: one the version lacks, when Metacello reads the baseline the image holds rather than that version's."

	| directories |
	directories := self sourceDirectoriesOf: aName in: self commit.
	^ String streamContents: [ :stream |
			  stream << aName << ', which ' << projectVersion << ' of ' << self repository name.
			  directories ifEmpty: [ stream << ' does not hold' ] ifNotEmpty: [
					  stream << ' holds in several directories: '.
					  directories do: [ :each | stream << (each path relativeTo: Path root) pathString ] separatedBy: [ stream << ', ' ] ].
			  (directories isEmpty and: [ (aName beginsWith: 'BaselineOf') not ]) ifTrue: [
					  stream
					  <<
					  '. When the image holds a baseline of another version, load this project by itself first, with onConflictUseIncoming; ignoreImage; get before load' ] ]
]

{ #category : 'querying' }
MCPAttachedRepositoryMetacelloAdapter >> repositoryVersionString [

	^ self commit id
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> sourceDirectoriesOf: aName in: aCommit [
	"The source directory of aCommit that holds the package: the one my repository reads, or else the one the commit's own .project names, as an older version may keep its sources elsewhere. When neither holds it, every directory that does: Iceberg does not hand over the one the load's URL names."

	^ {
		  self repository subdirectoryPath.
		  aCommit project sourceDirectoryPath }
		  detect: [ :each | (self directoryOf: aName in: (aCommit fileSystem resolve: each) at: aCommit) exists ]
		  ifFound: [ :path | { (aCommit fileSystem resolve: path) } ]
		  ifNone: [ self directoriesIn: aCommit fileSystem holding: aName at: aCommit ]
]

{ #category : 'versions' }
MCPAttachedRepositoryMetacelloAdapter >> versionFrom: aVersionName [
	"The Monticello version of the package aVersionName names, at my project version: what Metacello loads before Pharo 12, by the name goferReferences gave it."

	self warnThatTheCheckoutStays.
	^ self packageNamed: (MCFileTreeRepository parseName: aVersionName) first
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> versionOfPackageNamed: aName [
	"The Monticello version of the package at the commit my project version names, read from Git's objects, or nil when that commit does not hold it, or holds several and does not say which one counts."

	| commit directories |
	commit := self commit.
	directories := self sourceDirectoriesOf: aName in: commit.
	directories size = 1 ifFalse: [ ^ nil ].
	^ (self readerOf: aName at: commit in: directories first) version
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> warnThatTheCheckoutStays [

	self commit = self repository headCommit ifFalse: [ MCPCheckoutLeftInPlace signalFor: self repository version: projectVersion ]
]
