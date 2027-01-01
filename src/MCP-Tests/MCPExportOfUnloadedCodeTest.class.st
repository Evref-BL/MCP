"
What an export, a commit and a change list say and do of code that the files hold and the image could not load. The second package of the checkout holds a class whose superclass comes from a package that no repository holds, and a method that extends that superclass.

	MCPExportOfUnloadedCodeTest debug: #testExportKeepsTheFilesOfWhatTheImageCouldNotLoad
"
Class {
	#name : 'MCPExportOfUnloadedCodeTest',
	#superclass : 'MCPExportSinceBaseTest',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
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

{ #category : 'asserting' }
MCPExportOfUnloadedCodeTest >> assertAChangeOfBetaKeepsTheOrphanIn: aRepositoryName at: aLocation [

	| result |
	self deny: (self class environment includesKey: self orphanName asSymbol).
	self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
	self assert: (self keptIn: (self changeListOf: aRepositoryName)) equals: { self orphanName }.
	result := self exportRepositoryNamed: aRepositoryName.
	self assert: (self keptIn: result) equals: { self orphanName }.
	self assert: (self uncommittedPathsIn: aLocation) asArray equals: { self betaPath }
]

{ #category : 'asserting' }
MCPExportOfUnloadedCodeTest >> assertAChangeOfTheOrphanKeepsItsSlotIn: aRepositoryName at: aLocation [
	"The class is loaded, with a slot that stands for the one whose class is missing."

	| file expected result |
	file := aLocation / 'src' / 'MCPLineEnds-B' / (self orphanName , '.class.st').
	expected := file contents copyReplaceAll: '^ 1' with: '^ 11'.
	self compile: 'one' answering: '11' in: self orphanName.
	result := self exportRepositoryNamed: aRepositoryName.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	self assertEmpty: (self keptIn: result).
	self assert: file contents equals: expected.
	self assert: (self uncommittedPathsIn: aLocation) size equals: 1
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> attachAgain: aRepositoryName at: aLocation [

	(self repositoryNamed: aRepositoryName) forget.
	self attachRepositoryNamed: aRepositoryName location: aLocation pathString packages: #(  )
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> changeListOf: aRepositoryName [

	^ self callToolNamed: 'repository_change_list' withArguments: { (#repository -> aRepositoryName) } asDictionary
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> checkOut: aBranchName in: aRepositoryName [
	"As the Iceberg browser does. It warns of what it cannot load."

	[ ((self repositoryNamed: aRepositoryName) branchNamed: aBranchName) checkout ]
		on: Warning
		do: [ :warning | warning resume ]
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
MCPExportOfUnloadedCodeTest >> forgetLoads [
	"As in an image that got MCP after the package."

	MCPUnloadedCode records removeKey: 'MCPLineEnds-B' ifAbsent: [ ]
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> goBackOneCommitIn: aRepositoryName at: aLocation [

	self git: 'reset --hard HEAD~1' in: aLocation.
	self reload: aRepositoryName.
	self forgetLoads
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
MCPExportOfUnloadedCodeTest >> loadThroughIceberg: aRepositoryName [
	"As the Iceberg browser does, beside the tools."

	((self repositoryNamed: aRepositoryName) workingCopy packageNamed: 'MCPLineEnds-B') reload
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
MCPExportOfUnloadedCodeTest >> pullInto: aRepositoryName at: aLocation [

	self pullInto: aRepositoryName at: aLocation onWarning: [ :warning | warning resume ]
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> pullInto: aRepositoryName at: aLocation onWarning: aBlock [
	"Pull the branch 'other' as the Iceberg browser does, from a clone that has it as the branch of the checkout. It warns of what it cannot load."

	| branch origin |
	branch := self git: 'symbolic-ref --short HEAD' in: aLocation.
	origin := self temporaryRepositoryLocationNamed: 'MCP origin'.
	self withCleanRepositoryNamed: 'MCP origin' location: origin do: [
			| repository |
			self git: ('clone --bare . "{1}"' format: { origin pathString }) in: aLocation.
			self git: ('update-ref refs/heads/{1} refs/heads/other' format: { branch }) in: origin.
			self git: ('remote add origin "{1}"' format: { origin asZnUrl printString }) in: aLocation.
			repository := self repositoryNamed: aRepositoryName.
			[ repository pullFrom: (repository remoteNamed: 'origin') ]
				on: Warning
				do: aBlock ].
	self assert: (self git: 'rev-parse HEAD' in: aLocation) equals: (self git: 'rev-parse other' in: aLocation)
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
MCPExportOfUnloadedCodeTest >> stopPullInto: aRepositoryName at: aLocation [
	"Whoever pulls stops the load where it warns of the class that is missing. Before that, Iceberg can warn that the image has changes."

	self pullInto: aRepositoryName at: aLocation onWarning: [ :warning |
			(warning messageText includesSubstring: self missingClassName) ifTrue: [ warning return ].
			warning resume ]
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> takeHeadAsBaseOf: aRepositoryName at: aLocation [

	MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: aLocation) of: (self repositoryNamed: aRepositoryName)
]

{ #category : 'running' }
MCPExportOfUnloadedCodeTest >> tearDown [
	"The packages of the next test have the same names."

	self forgetLoads.
	super tearDown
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
MCPExportOfUnloadedCodeTest >> testExportDeletesTheFileOfAClassRemovedBeforeAStoppedPull [
	"The pull changes the class, but the load stops before it. The class is missing because the image removed it."

	self withOrphanOnBranchDo: [ :repositoryName :location |
			| file result |
			self git: 'checkout -q other' in: location.
			file := self betaFileIn: location.
			self write: (file contents copyReplaceAll: '^ 1' with: '^ 11') to: file.
			self commitAllIn: location message: 'Change a method'.
			self git: 'checkout -q -' in: location.
			[
				self createClassNamed: 'MCPLineEndsLeaf' inPackageNamed: 'MCPLineEnds-B'.
				self removeClassNamed: 'MCPLineEndsBeta'.
				self stopPullInto: repositoryName at: location.
				self deny: (self class environment includesKey: #MCPLineEndsBeta).
				result := self exportRepositoryNamed: repositoryName.
				self assert: ((self dataFrom: result) at: #deleted ifAbsent: [ #(  ) ]) asArray equals: { self betaPath }.
				self assert: (self keptIn: result) equals: self keptNames ] ensure: [ self removeClassNamed: 'MCPLineEndsLeaf' ] ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportDeletesTheFileOfAClassThatARefusedLoadDidNotBringBack [
	"The image removed the class, and whoever loads the package again keeps that change."

	self withCheckoutDo: [ :repositoryName :location |
			[
				| package result version |
				self createClassNamed: 'MCPLineEndsLeaf' inPackageNamed: 'MCPLineEnds-B'.
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Add a class')).
				package := (self repositoryNamed: repositoryName) workingCopy packageNamed: 'MCPLineEnds-B'.
				version := ((self repositoryNamed: repositoryName) headCommit versionFor: package) mcVersion.
				self removeClassNamed: 'MCPLineEndsLeaf'.
				version package workingCopy modified: true.
				[ version load ]
					on: MCMergeOrLoadWarning
					do: [ :warning | warning cancel ].
				self deny: (self class environment includesKey: #MCPLineEndsLeaf).
				result := self exportRepositoryNamed: repositoryName.
				self
					assert: ((self dataFrom: result) at: #deleted ifAbsent: [ #(  ) ]) asArray
					equals: #( 'src/MCPLineEnds-B/MCPLineEndsLeaf.class.st' ).
				self assertEmpty: (self keptIn: result) ] ensure: [ self removeClassNamed: 'MCPLineEndsLeaf' ] ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportDeletesTheFileOfAClassWhoseBaseLeftWithItsPackage [
	"class_remove removes a package with its last class. The files still define the base, and the image removed it."

	self withCheckoutDo: [ :repositoryName :location |
			[
				| result |
				self createClassNamed: 'MCPLineEndsRoot' inPackageNamed: 'MCPLineEnds-A'.
				self createClassNamed: 'MCPLineEndsLeaf' inPackageNamed: 'MCPLineEnds-B'.
				self reparent: 'MCPLineEndsLeaf' under: 'MCPLineEndsRoot'.
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Add two classes')).
				#( 'MCPLineEndsLeaf' 'MCPLineEndsRoot' 'MCPLineEndsAlpha' ) do: [ :each |
						self deny: (self resultIndicatesError: (self callToolNamed: 'class_remove' withArguments: {
										  (#name -> each).
										  (#force -> true) } asDictionary)) ].
				self
					assert: (MCPRepositoryCommand new loadedPackageNamesOf: (self repositoryNamed: repositoryName)) asArray
					equals: #( 'MCPLineEnds-B' ).
				result := self exportRepositoryNamed: repositoryName.
				self
					assert: ((self dataFrom: result) at: #deleted ifAbsent: [ #(  ) ]) asArray
					equals: #( 'src/MCPLineEnds-B/MCPLineEndsLeaf.class.st' ).
				self assertEmpty: (self keptIn: result) ] ensure: [
				#( 'MCPLineEndsLeaf' 'MCPLineEndsRoot' ) do: [ :each | self removeClassNamed: each ] ] ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportDeletesTheFilesOfAClassRemovedBeforeAPull [
	"The pull changes a method that another package adds to the class. The image cannot load it, because it removed the class."

	self withCheckoutDo: [ :repositoryName :location |
			| result |
			#( 'three ^ 3' 'three ^ 33' ) do: [ :each |
					(self classNamed: 'MCPLineEndsBeta') compile: each classified: '*MCPLineEnds-A'.
					self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: each)) ].
			self git: 'branch other' in: location.
			self goBackOneCommitIn: repositoryName at: location.
			(self classNamed: 'MCPLineEndsBeta') removeSelector: #three.
			self removeClassNamed: 'MCPLineEndsBeta'.
			self pullInto: repositoryName at: location.
			self deny: (self class environment includesKey: #MCPLineEndsBeta).
			result := self exportRepositoryNamed: repositoryName.
			self assert: ((self dataFrom: result) at: #deleted ifAbsent: [ #(  ) ]) asArray equals: {
					'src/MCPLineEnds-A/MCPLineEndsBeta.extension.st'.
					self betaPath }.
			self assertEmpty: (self keptIn: result) ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportDeletesTheFilesOfWhatTheImageLoadedAndRemovedSince [
	"The image got the class that was missing, loaded the rest beside the tools, and removed it."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			| result |
			self createMissingClass.
			self assert: (self keptIn: (self changeListOf: repositoryName)) equals: self keptNames.
			self loadThroughIceberg: repositoryName.
			self assert: ((self classNamed: self orphanName) includesSelector: #one).
			self removeClassNamed: self orphanName.
			(self classNamed: self missingClassName) removeSelector: #three.
			result := self exportRepositoryNamed: repositoryName.
			self assert: ((self dataFrom: result) at: #deleted ifAbsent: [ #(  ) ]) asArray equals: {
					('src/MCPLineEnds-B/{1}.extension.st' format: { self missingClassName }).
					('src/MCPLineEnds-B/{1}.class.st' format: { self orphanName }) }.
			self assertEmpty: (self keptIn: result) ]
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
MCPExportOfUnloadedCodeTest >> testExportKeepsAClassWhoseSlotClassIsMissing [
	"A slot such as a relation of Famix. Newer builds of Pharo 15 load the class with a slot that stands for the missing one. Elsewhere the reload fails where it compiles the method of the class."

	self withSlottedOrphanDo: [ :repositoryName :location |
			self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
			(self class environment includesKey: self orphanName asSymbol)
				ifTrue: [ self assertAChangeOfTheOrphanKeepsItsSlotIn: repositoryName at: location ]
				ifFalse: [ self assertAChangeOfBetaKeepsTheOrphanIn: repositoryName at: location ] ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsAClassWhoseSlotClassIsMissingWithoutAReload [

	self withSlottedOrphanDo: [ :repositoryName :location | self assertAChangeOfBetaKeepsTheOrphanIn: repositoryName at: location ]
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
MCPExportOfUnloadedCodeTest >> testExportKeepsTheChangeOfAClassThatAPullLeftOut [
	"The pull gives a class that the image has a superclass that it lacks, so the image keeps the class as it was."

	self withCheckoutDo: [ :repositoryName :location |
			[
				| file result |
				self createClassNamed: self orphanName inPackageNamed: 'MCPLineEnds-B'.
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Add a class')).
				file := location / 'src' / 'MCPLineEnds-B' / (self orphanName , '.class.st').
				self write: (file contents copyReplaceAll: 'Object' with: self missingClassName) to: file.
				self commitAllIn: location message: 'Give it another superclass'.
				self git: 'branch other' in: location.
				self goBackOneCommitIn: repositoryName at: location.
				self pullInto: repositoryName at: location.
				self createMissingClass.
				self assert: (self classNamed: self orphanName) superclass equals: Object.
				self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
				result := self exportRepositoryNamed: repositoryName.
				self assert: (self keptIn: result) equals: { self orphanName }.
				self assert: (self uncommittedPathsIn: location) asArray equals: { self betaPath } ] ensure: [ self removeOrphan ] ]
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
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatACheckoutOfABranchLeftOut [

	self withOrphanOnBranchDo: [ :repositoryName :location |
			self checkOut: 'other' in: repositoryName.
			self deny: (self class environment includesKey: self orphanName asSymbol).
			self createMissingClass.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatAFailedReloadLeftOut [
	"The image has all the classes that the slot names, but cannot make the slot: only the failed load tells. No Pharo makes a placeholder for this slot, because its definition does not begin with its name."

	self
		withOrphanFileHaving: '''InstanceVariableSlot => #width'''
		insteadOf: '''width'''
		do: [ :repositoryName :location |
				self assert: (self resultIndicatesError:
						 (self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary)).
				self assertAChangeOfBetaKeepsTheOrphanIn: repositoryName at: location ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatALoadBeforeTheAttachLeftOut [
	"The image already has the class that was missing when the checkout is attached."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self forgetLoads.
			self loadThroughIceberg: repositoryName.
			self createMissingClass.
			self attachAgain: repositoryName at: location.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatALoadBesideTheToolsLeftOut [
	"The image gets the class that was missing before a tool looks at the repository."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self forgetLoads.
			self loadThroughIceberg: repositoryName.
			self createMissingClass.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatAPullLeftOut [
	"Iceberg loads the changes of a pull without announcing it. The image gets the class that was missing before a tool looks at the repository."

	self withOrphanOnBranchDo: [ :repositoryName :location |
			self pullInto: repositoryName at: location.
			self deny: (self class environment includesKey: self orphanName asSymbol).
			self createMissingClass.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatAStoppedPullLeftOut [
	"Iceberg refers to the pulled commit all the same."

	self withOrphanOnBranchDo: [ :repositoryName :location |
			self stopPullInto: repositoryName at: location.
			self createMissingClass.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatAnImageAttachedToTheCheckoutLacks [
	"Only the state of the image and of the files tells: nothing was reloaded."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self forgetLoads.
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
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatTheImageLackedWhenItsPackageWasAdded [
	"The repository did not register the package when it was attached."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			#( #removePackages #addPackages ) do: [ :each |
					self forgetLoads.
					self deny: (self resultIndicatesError: (self callToolNamed: 'repository_update' withArguments: {
									  (#repository -> repositoryName).
									  (each -> #( 'MCPLineEnds-B' )) } asDictionary)) ].
			self createMissingClass.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
]

{ #category : 'tests' }
MCPExportOfUnloadedCodeTest >> testExportKeepsWhatTheImageLackedWhenTheCheckoutWasAttached [
	"The package was loaded before MCP. The image gets the class that was missing right after the attach."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self forgetLoads.
			self attachAgain: repositoryName at: location.
			self createMissingClass.
			self assertAChangeIn: repositoryName at: location leavesTheOrphanAnd: self betaPath ]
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
MCPExportOfUnloadedCodeTest >> testExportToAnAttachedSparseCheckoutKeepsWhatTheImageLacked [
	"The files that define it were left out, and nothing was reloaded."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self forgetLoads.
			self git: 'sparse-checkout set --cone src/MCPLineEnds-A' in: location.
			self attachAgain: repositoryName at: location.
			self takeHeadAsBaseOf: repositoryName at: location.
			self createMissingClass.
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
MCPExportOfUnloadedCodeTest >> withOrphanFileHaving: newText insteadOf: oldText do: aBlock [
	"The second package has a class with a slot and a method, committed with that change of its file. The image does not hold it."

	self withCheckoutDo: [ :repositoryName :location |
			[
				| file |
				self buildClassWith: ((self classCreationNamed: self orphanName superclassName: 'Object')
						 packageName: 'MCPLineEnds-B';
						 slots: #( 'width' );
						 yourself).
				self compile: 'one' answering: '1' in: self orphanName.
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Add an orphan')).
				file := location / 'src' / 'MCPLineEnds-B' / (self orphanName , '.class.st').
				self write: (file contents copyReplaceAll: oldText with: newText) to: file.
				self commitAllIn: location message: 'Need what the image lacks'.
				self adoptHeadOf: repositoryName.
				self removeClassNamed: self orphanName.
				aBlock value: repositoryName value: location ] ensure: [ self removeOrphan ] ]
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
MCPExportOfUnloadedCodeTest >> withOrphanOnBranchDo: aBlock [
	"The branch 'other' has the commit that adds the orphan. The checkout and the image are at the commit before it, and know nothing of it."

	self withOrphanIn: #tonel do: [ :repositoryName :location |
			self git: 'branch other' in: location.
			self goBackOneCommitIn: repositoryName at: location.
			aBlock value: repositoryName value: location ]
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> withSlottedOrphanDo: aBlock [
	"The image lacks the class of the slot, and what the slot's definition names by a symbol, which it can do without."

	self
		withOrphanFileHaving: ('''#width => {1} type: #MCPLineEndsNowhere opposite: #height''' format: { self missingClassName })
		insteadOf: '''width'''
		do: aBlock
]

{ #category : 'helpers' }
MCPExportOfUnloadedCodeTest >> writeIn: aFormatId repositoryNamed: aRepositoryName at: aLocation [
	"The checkout begins in Tonel."

	aFormatId = #tonel ifTrue: [ ^ self ].
	(aLocation / 'src') directories do: [ :each | each deleteAll ].
	(self repositoryNamed: aRepositoryName) workingCopy repositoryProperties fileFormatId: aFormatId
]
