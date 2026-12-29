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
		'filesAfter',
		'namesOfClassesOfSeveralNames'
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
MCPExportRepositoryCommand >> agreementText [
	"How the image and the files stand once the image has nothing to write."

	^ 'the image matches its files'
]

{ #category : 'private' }
MCPExportRepositoryCommand >> classesBelowRemovedOnes [
	"The classes to write whose superclass was removed from the image. Pharo leaves them below its obsolete copy, which no other image has."

	^ Array streamContents: [ :stream |
			  self packagesToWrite do: [ :each |
					  self packageOrganizer packageNamed: each name asSymbol ifPresent: [ :package |
							  stream nextPutAll:
								  ((package definedClasses select: [ :class | class superclass isNotNil and: [ class superclass isObsolete ] ]) asArray
									   sort: [ :a :b | a name <= b name ]) ] ] ]
]

{ #category : 'private' }
MCPExportRepositoryCommand >> definedNameIn: bytes [

	^ (self tonelFileFrom: bytes) ifNotNil: [ :file | file definedName ]
]

{ #category : 'private - filetree' }
MCPExportRepositoryCommand >> definition: aDefinition keepingStampIn: fileDefinitions [
	"A class whose comment the image did not change keeps the stamp its files give it: the image may have another, or none. The definition may be the image's own, so a copy takes the stamp."

	| filed |
	aDefinition isClassDefinition ifFalse: [ ^ aDefinition ].
	filed := fileDefinitions at: aDefinition description ifAbsent: [ ^ aDefinition ].
	filed comment = aDefinition comment ifFalse: [ ^ aDefinition ].
	^ aDefinition copy
		  instVarNamed: #commentStamp put: filed commentStamp;
		  yourself
]

{ #category : 'private' }
MCPExportRepositoryCommand >> deleteEmptyDirectoriesOf: anIcePackage [
	"The writers leave them in a sparse checkout, once the files it left out are gone again. git keeps no empty directory."

	| directory |
	directory := (self directoriesOf: { anIcePackage } in: repository) first.
	directory isDirectory ifFalse: [ ^ self ].
	(directory allDirectories sorted: [ :a :b | a path size > b path size ]) do: [ :each | each hasChildren ifFalse: [ each delete ] ]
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

{ #category : 'private - export' }
MCPExportRepositoryCommand >> exportPackage: anIcePackage in: aRepository through: aWriterClass [
	"A FileTree package has a file per method and says more than the image keeps, such as when a comment was written. Written whole, it would change in files that hold no change of the image, so what the files hold is read first, and only the rest is written. A package that has no files yet, or whose files cannot be read, is written whole. So is a Tonel package, but its files are read when it extends a class the image knows by several names, since the files may use another than the image gives."

	| files merge |
	(aWriterClass id = #filetree or: [ self extendsAClassOfSeveralNames: anIcePackage ]) ifFalse: [
		^ super exportPackage: anIcePackage in: aRepository through: aWriterClass ].
	files := (self snapshotInFilesOf: anIcePackage through: aWriterClass) ifNil: [
		         ^ super exportPackage: anIcePackage in: aRepository through: aWriterClass ].
	aWriterClass id = #filetree ifFalse: [
			^ self
				  exportSnapshot: (self snapshotOf: anIcePackage namedAs: files)
				  of: anIcePackage
				  in: aRepository
				  through: aWriterClass ].
	merge := self mergeOf: anIcePackage over: files.
	merge isEmpty ifTrue: [ ^ self ].
	self
		writeSnapshot: (self
				 snapshotOf: anIcePackage
				 holding: (merge mergedDefinitions collect: [ :each | self definition: each keepingStampIn: merge fileDefinitions ]))
		over: files
		of: anIcePackage
		through: aWriterClass
]

{ #category : 'private' }
MCPExportRepositoryCommand >> extendsAClassOfSeveralNames: anIcePackage [

	^ (MCPackage named: anIcePackage name) snapshot definitions anySatisfy: [ :each |
		  each isMethodDefinition and: [ each isExtensionMethod and: [ self namesOfClassesOfSeveralNames includes: each className ] ] ]
]

{ #category : 'private' }
MCPExportRepositoryCommand >> filesAfter [

	^ filesAfter ifNil: [ filesAfter := self filesNow ]
]

{ #category : 'private' }
MCPExportRepositoryCommand >> filesNow [

	^ self snapshotFilesFor: repository packages: self packagesToWrite
]

{ #category : 'private' }
MCPExportRepositoryCommand >> filesOf: anIcePackage [

	| directory |
	directory := (self directoriesOf: { anIcePackage } in: repository) first.
	^ self
		  bytesByPathOf: (directory isDirectory
				   ifTrue: [ directory allFiles ]
				   ifFalse: [ #(  ) ])
		  in: repository
]

{ #category : 'private' }
MCPExportRepositoryCommand >> formerPathOf: aPath in: files [
	"The path the same Tonel file had before the export, when only the case of its name differed, or nil. A class renamed so has its file renamed too."

	| name |
	name := (self definedNameIn: (files at: aPath)) ifNil: [ ^ nil ].
	^ filesBefore keys
		  detect: [ :each |
			  (each sameAs: aPath) and: [ (files includesKey: each) not and: [ (self definedNameIn: (filesBefore at: each)) = name ] ] ]
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> headWarnings [
	"What to say, to a caller that writes nothing, of an export that would refuse."

	^ (MCPTakeHeadCommand repository: repository) warnings , self warningsForClassesBelowRemovedOnes
]

{ #category : 'initialization' }
MCPExportRepositoryCommand >> initializeRepository: aRepository [

	repository := aRepository
]

{ #category : 'private' }
MCPExportRepositoryCommand >> keepFormerNamesOf: files [
	"The Tonel writer names a file as its class. A file whose name differed from it only in case gets its name back: on a disk that ignores case, git does not see that rename. The files are those of the packages, by path, as export left them."

	| root |
	root := repository location asFileReference.
	(files keys reject: [ :each | filesBefore includesKey: each ]) do: [ :path |
			(self formerPathOf: path in: files) ifNotNil: [ :former |
					| bytes |
					bytes := files removeKey: path.
					files at: former put: bytes.
					(root resolveString: path) ensureDelete.
					self write: bytes to: (root resolveString: former) ] ]
]

{ #category : 'private - filetree' }
MCPExportRepositoryCommand >> mergeOf: anIcePackage over: filesSnapshot [
	"The image's package, with the files' definition of all that both hold alike."

	| files head |
	head := MCPTakeHeadCommand repository: repository.
	files := head definitionsOf: filesSnapshot.
	^ MCPPackageMerge
		  image: (head definitionsOf: (self snapshotOf: anIcePackage namedAs: filesSnapshot))
		  base: files
		  files: files
		  known: nil
]

{ #category : 'private' }
MCPExportRepositoryCommand >> messageForClassesBelowRemovedOnes: classes [

	^ String streamContents: [ :stream |
			  | named |
			  named := classes first: (5 min: classes size).
			  stream << 'The image removed the superclass of '.
			  named do: [ :each | stream << each name << ' (' << each superclass originalName << ')' ] separatedBy: [ stream << ', ' ].
			  classes size > named size ifTrue: [ stream << ' and ' << (classes size - named size) printString << ' more' ].
			  stream << '. An export would write ' << named first superclass name
			  <<
			  ' as the superclass, which no other image has, so it refuses. With class_update, give each class a superclass that the image has, or remove the class. Then export again.' ]
]

{ #category : 'private' }
MCPExportRepositoryCommand >> namesOfClassesOfSeveralNames [
	"The name each class gives itself, of those the image also knows by another."

	^ namesOfClassesOfSeveralNames ifNil: [
			  | names |
			  names := Set new.
			  self class environment keysDo: [ :each | (self currentNameOfClassNamed: each) ifNotNil: [ :name | names add: name ] ].
			  namesOfClassesOfSeveralNames := names ]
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

{ #category : 'accessing' }
MCPExportRepositoryCommand >> nothingToWriteText [

	^ 'nothing to write, its files already hold what the image has.'
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> otherCodeInFilesText [
	"A sentence, after a blank, on what the files hold otherwise than the image and an export leaves as it is, or an empty string."

	^ ''
]

{ #category : 'private' }
MCPExportRepositoryCommand >> packagesToWrite [

	^ repository workingCopy loadedPackages
]

{ #category : 'private' }
MCPExportRepositoryCommand >> refuseClassesBelowRemovedOnes [

	self classesBelowRemovedOnes ifNotEmpty: [ :classes |
			MCPCommandError
				signalErrorCode: #RepositoryClassBelowRemovedClass
				message: (self messageForClassesBelowRemovedOnes: classes)
				details: {
						(#repository -> repository name).
						(#classes -> (classes collect: [ :each | each name asString ])) } asDictionary ]
]

{ #category : 'private' }
MCPExportRepositoryCommand >> replace: writtenFiles with: files of: anIcePackage [
	"Files go before others are written: two names that differ only in case are one file on some disks."

	| root |
	root := repository location asFileReference.
	writtenFiles keysDo: [ :path | (files includesKey: path) ifFalse: [ (root resolveString: path) ensureDelete ] ].
	files keysAndValuesDo: [ :path :bytes |
			(writtenFiles at: path ifAbsent: [ nil ]) = bytes ifFalse: [
					| file |
					file := root resolveString: path.
					file parent ensureCreateDirectory.
					self write: bytes to: file ] ].
	self deleteEmptyDirectoriesOf: anIcePackage
]

{ #category : 'private - filetree' }
MCPExportRepositoryCommand >> snapshotInFilesOf: anIcePackage through: aWriterClass [

	| directory |
	directory := self repositorySourceDirectoryFor: repository.
	^ [
		  self withoutLeavingFiletreeMarkerIn: directory do: [
				  (self
					   versionIn: (self sourceRepositoryFor: repository writer: aWriterClass at: directory)
					   for: anIcePackage
					   writer: aWriterClass) ifNotNil: [ :version | version snapshot ] ] ]
		  on: Error
		  do: [ nil ]
]

{ #category : 'private' }
MCPExportRepositoryCommand >> snapshotOf: anIcePackage holding: definitions [
	"The writers take the package's name from its organization."

	| organization |
	organization := (MCPackage named: anIcePackage name) snapshot definitions select: [ :each | each isOrganizationDefinition ].
	^ MCSnapshot fromDefinitions: organization asArray , definitions asArray
]

{ #category : 'executing' }
MCPExportRepositoryCommand >> takeHead [
	"When git moved HEAD, the image takes it before anything is written, which refuses when the files hold changes the image lacks. Classes that no other image could load are refused first."

	self refuseClassesBelowRemovedOnes.
	(MCPTakeHeadCommand repository: repository) execute
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> unloadedPackageNames [

	^ self unloadedPackageNamesOf: repository
]

{ #category : 'private' }
MCPExportRepositoryCommand >> warningsForClassesBelowRemovedOnes [

	^ self classesBelowRemovedOnes
		  ifEmpty: [ #(  ) ]
		  ifNotEmpty: [ :classes | { (self messageForClassesBelowRemovedOnes: classes) } ]
]

{ #category : 'executing' }
MCPExportRepositoryCommand >> write [

	| files packages |
	packages := self packagesToWrite.
	directoriesBefore := self existingDirectoryPathsOf: packages in: repository.
	filesBefore := self snapshotFilesFor: repository packages: packages.
	self writePackages.
	files := self filesNow.
	self keepFormerNamesOf: files.
	self restoreWhatExportOnlyRewrote: files in: repository fromSnapshot: filesBefore
]

{ #category : 'private' }
MCPExportRepositoryCommand >> writePackages [

	self exportLoadedPackagesFrom: repository
]

{ #category : 'private' }
MCPExportRepositoryCommand >> writeSnapshot: aSnapshot over: filesSnapshotOrNil of: anIcePackage through: aWriterClass [
	"Write first what the files hold, nil when they hold nothing of the package, then the snapshot. Leave a difference only where the two differ, as MCPPackageFiles says. Every file gets back the bytes it had when a writer fails."

	| before files unchanged |
	before := self filesOf: anIcePackage.
	unchanged := Dictionary new.
	[
		filesSnapshotOrNil ifNotNil: [ :snapshot |
				self
					exportSnapshot: snapshot
					of: anIcePackage
					in: repository
					through: aWriterClass.
				unchanged := self filesOf: anIcePackage ].
		self
			exportSnapshot: aSnapshot
			of: anIcePackage
			in: repository
			through: aWriterClass ] ifCurtailed: [ self replace: (self filesOf: anIcePackage) with: before of: anIcePackage ].
	files := MCPPackageFiles before: before unchanged: unchanged after: (self filesOf: anIcePackage).
	self replace: files after with: files result of: anIcePackage.
	^ files
]

{ #category : 'accessing' }
MCPExportRepositoryCommand >> writtenPaths [

	^ self writtenPathsFrom: filesBefore to: self filesAfter newDirectories: self newDirectoryPaths
]
