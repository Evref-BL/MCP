"
Writes a registered repository's packages to its checkout, for repository_export and repository_commit, and answers what that changed.

execute runs both steps. takeHead refuses, before anything is written, when an export would undo what the files hold. write then writes every package the image has, and puts back what the writers changed though the image did not. After it, writtenPaths and deletedPaths say what changed.

repository: answers an instance of my subclass for a checkout that holds the commit its packages in the image were built from, as a checkout of Pharo does.

	export := MCPExportRepositoryCommand repository: aRepository.
	export execute.
	export writtenPaths
"
Class {
	#name : 'MCPExportRepositoryCommand',
	#superclass : 'MCPRepositoryWorkingCopyCommand',
	#instVars : [
		'repository',
		'filesBefore',
		'directoriesBefore',
		'filesAfter'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPExportRepositoryCommand class >> repository: aRepository [

	^ ((MCPRepositoryCommand new baseCommitIdOf: aRepository) ifNil: [ self ] ifNotNil: [ MCPExportSinceBaseCommand ]) new
		  initializeRepository: aRepository
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> deletedPaths [

	^ self deletedPathsFrom: filesBefore to: self filesAfter
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> differingPackageNames [
	"The packages an export would change."

	^ self imageDifferingPackageNamesFor: repository
]

{ #category : 'executing' }
MCPExportRepositoryCommand >> execute [
	"The two steps, for a caller that has nothing to check between them."

	self
		takeHead;
		write
]

{ #category : 'private' }
MCPExportRepositoryCommand >> filesAfter [

	^ filesAfter ifNil: [ filesAfter := self filesNow ]
]

{ #category : 'private' }
MCPExportRepositoryCommand >> filesNow [

	^ self snapshotFilesFor: repository packages: self packagesToWrite
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> headWarnings [
	"What to say, to a caller that writes nothing, of an export that would refuse."

	^ (MCPTakeHeadCommand repository: repository) warnings
]

{ #category : 'initialization' }
MCPExportRepositoryCommand >> initializeRepository: aRepository [

	repository := aRepository
]

{ #category : 'private' }
MCPExportRepositoryCommand >> newDirectoryPaths [
	"The directories of the packages that had none before."

	^ (self existingDirectoryPathsOf: self packagesToWrite in: repository) reject: [ :each | directoriesBefore includes: each ]
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> note [
	"What the caller should know of how the packages were written, or an empty string."

	^ ''
]

{ #category : 'private' }
MCPExportRepositoryCommand >> packagesToWrite [

	^ repository workingCopy loadedPackages
]

{ #category : 'executing' }
MCPExportRepositoryCommand >> takeHead [
	"When git moved HEAD, the image takes it before anything is written, which refuses when the files hold changes the image lacks."

	(MCPTakeHeadCommand repository: repository) execute
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> unloadedPackageNames [

	^ self unloadedPackageNamesOf: repository
]

{ #category : 'executing' }
MCPExportRepositoryCommand >> write [

	| packages |
	packages := self packagesToWrite.
	directoriesBefore := self existingDirectoryPathsOf: packages in: repository.
	filesBefore := self snapshotFilesFor: repository packages: packages.
	self writePackages.
	self restoreWhatExportOnlyRewrote: self filesNow in: repository fromSnapshot: filesBefore
]

{ #category : 'private' }
MCPExportRepositoryCommand >> writePackages [

	self exportLoadedPackagesFrom: repository
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> writtenPaths [

	^ self writtenPathsFrom: filesBefore to: self filesAfter newDirectories: self newDirectoryPaths
]
