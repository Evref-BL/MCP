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
	"Defined here too for the Pharo versions whose Iceberg adapter has no such method. A package the version lacks is asked for when Metacello reads the baseline the image holds rather than that version's, so the error says how to load that one."

	^ (self versionOfPackageNamed: aName) ifNil: [
			  NotFound signal: (String streamContents: [ :stream |
						   stream << aName << ', which ' << projectVersion << ' of ' << self repository name
						   <<
						   ' does not hold. When the image holds a baseline of another version, load this project by itself first, with onConflictUseIncoming; ignoreImage; get before load' ]) ]
]

{ #category : 'accessing' }
MCPAttachedRepositoryMetacelloAdapter >> packageNamed: aName ifPresent: presentBlock ifAbsent: absentBlock [

	^ (self versionOfPackageNamed: aName) ifNil: [ absentBlock value ] ifNotNil: [ :version | presentBlock value: version ]
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> readerOf: aPackage at: aCommit in: aRelativePath [
	"Iceberg's reader of the package's version at aCommit, reading the directory at aRelativePath. Given its version, the reader looks in the source directory of the repository first, which aCommit may not have."

	| reader |
	reader := aCommit readerClass on: aCommit libgitCommit.
	[ reader iceVersion: (aCommit versionFor: aPackage) ]
		on: IceMissingRepositoryEntry
		do: [ :missing | "The directory given next is the one to read." missing return ].
	^ reader
		  packageDirectory: aRelativePath pathString;
		  yourself
]

{ #category : 'querying' }
MCPAttachedRepositoryMetacelloAdapter >> repositoryVersionString [

	^ self commit id
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> sourceDirectoryPathOf: aPackageDirectoryName in: aCommit [
	"The source directory of aCommit that holds the package: the one my repository reads, or else the one the commit's own .project names, as an older version may keep its sources elsewhere. nil when neither holds it."

	^ {
		  self repository subdirectoryPath.
		  aCommit project sourceDirectoryPath }
		  detect: [ :each | (aCommit fileSystem resolve: each / aPackageDirectoryName) exists ]
		  ifNone: [ nil ]
]

{ #category : 'versions' }
MCPAttachedRepositoryMetacelloAdapter >> versionFrom: aVersionName [
	"The Monticello version of the package aVersionName names, at my project version: what Metacello loads before Pharo 12, by the name goferReferences gave it."

	self warnThatTheCheckoutStays.
	^ self packageNamed: (MCFileTreeRepository parseName: aVersionName) first
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> versionOfPackageNamed: aName [
	"The Monticello version of the package at the commit my project version names, read from Git's objects, or nil when that commit does not hold it."

	| commit directoryName package sourceDirectoryPath |
	commit := self commit.
	package := IcePackage named: aName repository: self repository.
	directoryName := (commit writerClass directoryNameFor: package) asString.
	sourceDirectoryPath := (self sourceDirectoryPathOf: directoryName in: commit) ifNil: [ ^ nil ].
	^ (self readerOf: package at: commit in: sourceDirectoryPath / directoryName) version
]

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> warnThatTheCheckoutStays [

	self commit = self repository headCommit ifFalse: [ MCPCheckoutLeftInPlace signalFor: self repository version: projectVersion ]
]
