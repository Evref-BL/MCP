"
What an export, a commit and a change list say and do of code that the files hold and the image could not load. The second package of the checkout holds a class whose superclass comes from a package that no repository holds, and a method that extends that superclass.

	MCPExportOfUnloadedCodeTest debug: #testExportKeepsTheFilesOfWhatTheImageCouldNotLoad
"
Class {
	#name : 'MCPExportOfUnloadedCodeTest',
	#superclass : 'MCPExportSinceBaseTest',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'asserting' }
MCPExportOfUnloadedCodeTest >> assertAChangeIn: aRepositoryName at: aLocation leavesTheOrphanAnd: aPath [
	"Only the method that the image changed shows in git, and the answer names what the files keep."

	| result |
	self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
	result := self exportRepositoryNamed: aRepositoryName.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	self assert: (self uncommittedPathsIn: aLocation) asArray equals: { aPath }.
	self assert: ((self dataFrom: result) at: #kept ifAbsent: [ #(  ) ]) asArray equals: self keptNames.
	self deny: ((self dataFrom: result) includesKey: #deleted).
	self keptNames do: [ :each |
		self assert: ((self summaryFrom: result) includesSubstring: each) description: (self summaryFrom: result) ]
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> changeListOf: aRepositoryName [

	^ self callToolNamed: 'repository_change_list' withArguments: { (#repository -> aRepositoryName) } asDictionary
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> createMissingClass [

	self createClassNamed: self missingClassName inPackageNamed: self missingPackageName
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> createOrphan [
	"With a method on each side, and one that its package adds to its superclass."

	self createMissingClass.
	self createClassNamed: self orphanName inPackageNamed: 'MCPLineEnds-B'.
	self reparent: self orphanName under: self missingClassName.
	self compile: 'one' answering: '1' in: self orphanName.
	(self classNamed: self orphanName) class compile: 'two ^ 2' classified: 'accessing'.
	(self classNamed: self missingClassName) compile: 'three ^ 3' classified: '*MCPLineEnds-B'
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> keptIn: aResult [

	^ ((self dataFrom: aResult) at: #kept ifAbsent: [ #(  ) ]) asArray
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> keptNames [

	^ {
		  (self missingClassName , '>>three').
		  self orphanName }
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> missingClassName [
	"Of a package that no repository holds."

	^ 'MCPLineEndsMissing'
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> missingPackageName [

	^ 'MCPLineEndsElsewhere'
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> orphanName [

	^ 'MCPLineEndsOrphan'
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> reload: aRepositoryName [

	| result |
	result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> aRepositoryName) } asDictionary.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result)
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> removeOrphan [

	self removeClassNamed: self orphanName.
	self removeClassNamed: self missingClassName.
	self removePackageNamed: self missingPackageName
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> takeHeadAsBaseOf: aRepositoryName at: aLocation [

	MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: aLocation) of: (self repositoryNamed: aRepositoryName)
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testChangeListNamesWhatTheImageCouldNotLoad [
	"It is no change of the image, which an export would write. Once the image has what was missing, only a reload is left to do."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			| result |
			result := self changeListOf: repositoryName.
			self deny: ((self dataFrom: result) includesKey: #imageModifiedPackages).
			self assert: (self keptIn: result) equals: self keptNames.
			self
				assert:
				((self summaryFrom: result) includesSubstring:
					 (', which the image could not load without {1}.' format: { self missingClassName }))
				description: (self summaryFrom: result).
			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			result := self changeListOf: repositoryName.
			self assert: ((self dataFrom: result) at: #imageModifiedPackages) asArray equals: { 'MCPLineEnds-B' }.
			self assert: (self keptIn: result) equals: self keptNames.
			self createMissingClass.
			result := self changeListOf: repositoryName.
			self assert: (self keptIn: result) equals: self keptNames.
			self
				assert: ((self summaryFrom: result) includesSubstring: ', which the image could not load. repository_reload')
				description: (self summaryFrom: result) ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testCommitKeepsTheFilesOfWhatTheImageCouldNotLoad [
	"With nothing else to commit, it refuses, and says what the files keep all the same."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			| result |
			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			result := self commitRepositoryNamed: repositoryName message: 'Change a method'.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assert: (self git: 'show --name-only --format= HEAD' in: location) equals: self betaPath.
			self assert: (self keptIn: result) equals: self keptNames.
			self assert: ((self summaryFrom: result) includesSubstring: self orphanName).
			result := self commitRepositoryNamed: repositoryName message: 'Change nothing'.
			self assert: (self resultIndicatesError: result).
			self assert: ((self summaryFrom: result) includesSubstring: self orphanName) description: (self summaryFrom: result).
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportDeletesTheFilesOfWhatTheImageRemoved [
	"A class and what other packages of the repository have on it, beside what the image could not load."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			[
				| result |
				self createClassNamed: 'MCPLineEndsRoot' inPackageNamed: 'MCPLineEnds-A'.
				self createClassNamed: 'MCPLineEndsLeaf' inPackageNamed: 'MCPLineEnds-B'.
				self reparent: 'MCPLineEndsLeaf' under: 'MCPLineEndsRoot'.
				(self classNamed: 'MCPLineEndsRoot') compile: 'three ^ 3' classified: '*MCPLineEnds-B'.
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Add two classes')).
				#( 'MCPLineEndsLeaf' 'MCPLineEndsRoot' ) do: [ :each | self removeClassNamed: each ].
				result := self exportRepositoryNamed: repositoryName.
				self
					assert: ((self dataFrom: result) at: #deleted) asArray
					equals: #( 'src/MCPLineEnds-A/MCPLineEndsRoot.class.st' 'src/MCPLineEnds-B/MCPLineEndsLeaf.class.st'
						   'src/MCPLineEnds-B/MCPLineEndsRoot.extension.st' ).
				self assert: (self keptIn: result) equals: self keptNames ] ensure: [
				#( 'MCPLineEndsLeaf' 'MCPLineEndsRoot' ) do: [ :each | self removeClassNamed: each ] ] ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsAClassWhoseTraitIsMissing [
	"Monticello does not say that a class requires its traits."

	self withCheckoutDo: [ :repositoryName :location |
			[
				| result |
				self callToolNamed: 'class_create' withArguments: {
						(#name -> self missingClassName).
						(#superclass -> 'Trait').
						(#package -> self missingPackageName) } asDictionary.
				self createClassNamed: self orphanName inPackageNamed: 'MCPLineEnds-B'.
				self deny: (self resultIndicatesError: (self callToolNamed: 'class_update' withArguments: {
								  (#name -> self orphanName).
								  (#traits -> { self missingClassName }) } asDictionary)).
				self compile: 'one' answering: '1' in: self orphanName.
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Add an orphan')).
				self removeOrphan.
				self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
				result := self exportRepositoryNamed: repositoryName.
				self assert: (self uncommittedPathsIn: location) asArray equals: { self betaPath }.
				self assert: (self keptIn: result) equals: { self orphanName } ] ensure: [ self removeOrphan ] ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsTheBytesOfAFileTheImageCouldNotLoad [
	"The writer would not write it so."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			| file |
			file := location / 'src' / 'MCPLineEnds-B' / (self orphanName , '.class.st').
			self write: (file contents copyReplaceAll: '^ 1' with: '^    1    "unlike the writer"   ') , String lf , String lf to: file.
			self commitAllIn: location message: 'Write by hand'.
			self reload: repositoryName.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsTheFileOfAClassTheImageHasOtherwise [
	"The image keeps the class it has when the superclass that the files give it is missing. A change of that class in the image is written."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			| result |
			self createClassNamed: self orphanName inPackageNamed: 'MCPLineEnds-B'.
			self reload: repositoryName.
			self assert: (self classNamed: self orphanName) superclass equals: Object.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath.
			self reparent: self orphanName under: 'MCPLineEndsBeta'.
			result := self exportRepositoryNamed: repositoryName.
			self assert: ((self dataFrom: result) at: #written) asArray equals: { 'src/MCPLineEnds-B/MCPLineEndsOrphan.class.st' }.
			self assert: (self keptIn: result) equals: { (self missingClassName , '>>three') } ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsTheFilesOfWhatTheImageCouldNotLoad [

	self
		withOrphanIn: #tonel
		do: [ :repositoryName :location | self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatAnImageAttachedToTheCheckoutLacks [
	"Only the state of the image and of the files tells: nothing was reloaded."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			MCPUnloadedCode records removeKey: (self repositoryNamed: repositoryName).
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatTheImageCouldLoadSince [
	"The image got the class that was missing, but not yet what needs it."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self createMissingClass.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath.
			self reload: repositoryName.
			self assert: (self classNamed: self orphanName) superclass name asString equals: self missingClassName.
			self assertEmpty: (self keptIn: (self changeListOf: repositoryName)) ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportSinceTheBaseKeepsTheFilesOfWhatTheImageCouldNotLoad [

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self takeHeadAsBaseOf: repositoryName at: location.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportToASparseCheckoutDeletesTheFilesOfWhatTheImageRemoved [
	"The file of the class was left out, and that of the method another package adds to it was not. The method is removed first: before Pharo 12, the removal of its class alone does not mark the other package as changed."

	self withCheckoutDo: [ :repositoryName :location |
			| class result |
			class := self classNamed: 'MCPLineEndsBeta'.
			class compile: 'three ^ 3' classified: '*MCPLineEnds-A'.
			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Extend a class')).
			self takeHeadAsBaseOf: repositoryName at: location.
			self git: 'sparse-checkout set --cone src/MCPLineEnds-A' in: location.
			self deny: (self betaFileIn: location) exists.
			class removeSelector: #three.
			self removeClassNamed: 'MCPLineEndsBeta'.
			result := self exportRepositoryNamed: repositoryName.
			self assert: ((self dataFrom: result) at: #deleted ifAbsent: [ #(  ) ]) asArray equals: {
					'src/MCPLineEnds-A/MCPLineEndsBeta.extension.st'.
					self betaPath }.
			self assertEmpty: (self keptIn: result) ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportToASparseCheckoutKeepsTheFilesOfWhatTheImageCouldNotLoad [

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self takeHeadAsBaseOf: repositoryName at: location.
			self git: 'sparse-checkout set --cone src/MCPLineEnds-A' in: location.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportToFiletreeKeepsTheFilesOfWhatTheImageCouldNotLoad [

	self withOrphanIn: #filetree do: [ :repositoryName :location |
			self
				assertAChangeIn: repositoryName
				at: location
				leavesTheOrphanAnd: 'src/MCPLineEnds-B.package/MCPLineEndsBeta.class/instance/one.st' ]
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> withOrphanIn: aFormatId do: aBlock [
	"The second package has a class whose superclass the image lacks, and a method of that superclass. Both are committed. The image does not hold them: it reloads the package, which leaves them out."

	self withCheckoutDo: [ :repositoryName :location |
			[
				self writeIn: aFormatId repositoryNamed: repositoryName at: location.
				self createOrphan.
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Add an orphan')).
				self removeOrphan.
				self reload: repositoryName.
				self deny: (self class environment includesKey: self orphanName asSymbol).
				aBlock value: repositoryName value: location ] ensure: [ self removeOrphan ] ]
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> writeIn: aFormatId repositoryNamed: aRepositoryName at: aLocation [
	"The checkout begins in Tonel."

	aFormatId = #tonel ifTrue: [ ^ self ].
	(aLocation / 'src') directories do: [ :each | each deleteAll ].
	(self repositoryNamed: aRepositoryName) workingCopy repositoryProperties fileFormatId: aFormatId
]
