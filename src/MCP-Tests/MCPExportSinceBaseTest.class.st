"
What the repository tools do with an image older than its checkout, as one of Pharo is: exports write what the image changed since the commit it was built from, and nothing else. It takes from its superclass the checkouts and the calls, and none of its tests.
"
Class {
	#name : 'MCPExportSinceBaseTest',
	#superclass : 'MCPRepositoryHeadTest',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'helpers' }
MCPExportSinceBaseTest >> alphaPath [

	^ 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st'
]

{ #category : 'asserting' }
MCPExportSinceBaseTest >> assertAChangeOf: aSelector isExportedAloneTo: aRepositoryName at: aLocation [
	"The files keep what HEAD holds of the class."

	self assertSilentExportOf: aRepositoryName.
	self assertEmpty: (self uncommittedPathsIn: aLocation).
	self compile: aSelector answering: '3' in: 'MCPLineEndsAlpha'.
	self assertSilentExportOf: aRepositoryName.
	self assert: (self uncommittedPathsIn: aLocation) equals: { self alphaPath }.
	self assert: (self git: 'diff --numstat' in: aLocation) equals: (String streamContents: [ :stream |
				 stream
					 << '1';
					 tab;
					 << '1';
					 tab;
					 << self alphaPath ])
]

{ #category : 'asserting' }
MCPExportSinceBaseTest >> assertChangeListOf: aRepositoryName says: aString [

	self
		assert:
		(self summaryFrom:
			 (self callToolNamed: 'repository_change_list' withArguments: { (#repository -> aRepositoryName) } asDictionary))
		equals: ('Repository {1} has {2}' format: {
			 aRepositoryName.
			 aString })
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> attachWorktreeOf: aLocation named: aRepositoryName at: aWorktreeLocation [

	self git: 'worktree add --quiet --detach ' , (self shellQuote: aWorktreeLocation pathString) in: aLocation.
	self attachRepositoryNamed: aRepositoryName location: aWorktreeLocation pathString packages: #(  )
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> betaPath [

	^ 'src/MCPLineEnds-B/MCPLineEndsBeta.class.st'
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> gammaPath [

	^ 'src/MCPLineEnds-B/MCPLineEndsGamma.class.st'
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> registrationAt: aCommitId [
	"A registration without a checkout, as an image lists the projects it was built with."

	| registration |
	registration := IceLibgitRepository new.
	registration name: 'mcp-registration'.
	registration workingCopy referenceCommit: (IceUnknownCommit new
			 repository: registration;
			 id: aCommitId;
			 yourself).
	^ registration
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> reloadOnlyAlphaThrough: aRepositoryName [
	"The image has the other package too, and leaves it as it was."

	| result |
	self callToolNamed: 'repository_update' withArguments: {
			(#repository -> aRepositoryName).
			(#removePackages -> #( 'MCPLineEnds-B' )) } asDictionary.
	result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> aRepositoryName) } asDictionary.
	self deny: (self resultIndicatesError: result) description: (self textFrom: result)
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> repositoryNamed: aRepositoryName [

	^ IceRepository repositories detect: [ :each | each name asString = aRepositoryName ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAReloadGivesTheCommitToTheOtherWorktree [

	self withOlderRegisteredImageDo: [ :repositoryName :location :secondName :second |
			self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			self attachWorktreeOf: location named: secondName at: second.
			self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
			self assertAChangeOf: 'two' isExportedAloneTo: secondName at: second ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAReloadOfOnePackageLeavesTheOtherWorktreeItsBase [
	"The image still has the other package as the first commit does, so an export must not write that over the files."

	self withOlderRegisteredImageDo: [ :repositoryName :location :secondName :second |
			| base |
			self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			self attachWorktreeOf: location named: secondName at: second.
			base := MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: secondName).
			self reloadOnlyAlphaThrough: repositoryName.
			self assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: secondName)) equals: base.
			self assertAChangeOf: 'two' isExportedAloneTo: secondName at: second ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testARemovedClassLeavesASparseCheckout [
	"Its file is not on disk, and git does not look for one it left out. The export names it, and a commit takes the removal."

	self withSparseCheckoutDo: [ :repositoryName :location |
			| result |
			self removeClassNamed: 'MCPLineEndsGamma'.
			result := self exportRepositoryNamed: repositoryName.
			self assert: ((self dataFrom: result) at: #deleted) asArray equals: { self gammaPath }.
			self assert: (self uncommittedPathsIn: location) equals: { self gammaPath }.
			self deny: (self betaFileIn: location) parent exists.

			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Remove a class')).
			self assert: (self git: 'diff --name-status HEAD~1' in: location) equals: (String streamContents: [ :stream |
						 stream
							 << 'D';
							 tab;
							 << self gammaPath ]).
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testASecondWorktreeTakesTheBaseOfTheFirst [
	"The first checkout took the place of the registration, so it alone knows the commit the image was built from."

	self withOlderImageDo: [ :repositoryName :location |
			| second |
			second := self temporaryRepositoryLocationNamed: 'mcp-second'.
			self withCleanRepositoryNamed: 'mcp-second' location: second do: [
					self attachWorktreeOf: location named: 'mcp-second' at: second.
					self
						assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: 'mcp-second'))
						equals: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: repositoryName)).
					self assertAChangeOf: 'one' isExportedAloneTo: 'mcp-second' at: second ] ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAnImageLikeItsBaseWritesNothing [

	self withOlderImageDo: [ :repositoryName :location |
			self assertEmpty: (self changeListWarningsOf: repositoryName).
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAnImageWithOtherCodeThanItsFilesIsNotSaidToMatchThem [
	"The image changed nothing, so nothing is to be written, but the files hold what HEAD changed since the commit the image was built from."

	self withOlderImageDo: [ :repositoryName :location |
		| result |
		self
			assertChangeListOf: repositoryName
			says:
			'no uncommitted changes: its files hold all that the image changed and git sees none. The files hold other code than the image in MCPLineEnds-A, MCPLineEnds-B, which an export leaves as it is.'.
		result := self commitRepositoryNamed: repositoryName message: 'Never made'.
		self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryNothingToCommit'.
		self assert: ((self summaryFrom: result) endsWith:
			 'has nothing to commit: its files hold all that the image changed and git sees no change in its checkout. The files hold other code than the image in MCPLineEnds-A, MCPLineEnds-B, which an export leaves as it is.').
		self assert: ((self summaryFrom: (self exportRepositoryNamed: repositoryName)) includesSubstring:
			 'nothing to write, its files already hold what the image changed.').

		self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
		self
			assertChangeListOf: repositoryName
			says: 'uncommitted changes. The files hold other code than the image in MCPLineEnds-B, which an export leaves as it is.' ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAnUncommittedEditTheImageLacksIsSaid [
	"Nothing marks the package: the image holds it as HEAD does."

	self withCheckoutDo: [ :repositoryName :location |
		MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: location) of: (self repositoryNamed: repositoryName).
		self assertChangeListOf: repositoryName says: 'no uncommitted changes: the image matches its files and git sees none.'.
		self method: 'two' answering: '22' ofFile: (self betaFileIn: location).
		self
			assertChangeListOf: repositoryName
			says: 'uncommitted changes. The files hold other code than the image in MCPLineEnds-B, which an export leaves as it is.'.
		self assert: (self changeListPathsOf: repositoryName) equals: { self betaPath } ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAttachAfterACommitKnowsWhatTheImageCommitted [
	"The image was built from an older commit still, and it holds one change that HEAD has too. Changing that again undoes nothing."

	self withOlderRegisteredImageDo: [ :repositoryName :location :secondName :second |
			| commitId |
			self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			commitId := MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: repositoryName).
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Eleven')).
			self attachWorktreeOf: location named: secondName at: second.
			self assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: secondName)) equals: commitId.
			self assertAChangeOf: 'one' isExportedAloneTo: secondName at: second.

			self compile: 'two' answering: '4' in: 'MCPLineEndsAlpha'.
			self
				assert: ((self errorFrom: (self exportRepositoryNamed: secondName)) at: #names) asArray
				equals: #( 'MCPLineEndsAlpha>>two' ) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAttachAfterAReloadOfOnePackageKeepsTheOlderBase [
	"Neither the registration nor the checkout that was reloaded says that the image has all the packages of the newer commit."

	self withOlderRegisteredImageDo: [ :repositoryName :location :secondName :second |
			| base |
			self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			base := MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: repositoryName).
			self reloadOnlyAlphaThrough: repositoryName.
			self attachWorktreeOf: location named: secondName at: second.
			self assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: secondName)) equals: base.
			self assertAChangeOf: 'two' isExportedAloneTo: secondName at: second ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAttachAfterAReloadTakesTheCommitReloaded [
	"The registration still refers to the commit the image was built from, and the image holds a newer one."

	self withOlderRegisteredImageDo: [ :repositoryName :location :secondName :second |
			self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
			self attachWorktreeOf: location named: secondName at: second.
			self
				assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: secondName))
				equals: (self git: 'rev-parse HEAD' in: location).
			self assertAChangeOf: 'two' isExportedAloneTo: secondName at: second ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAttachReadsTheBaseFromARegistrationOfAnotherName [
	"The name of a checkout is often the one of its folder, not the one the image lists the project under."

	self withNewerImageDo: [ :repositoryName :location |
			| commitId registration repository |
			repository := self repositoryNamed: repositoryName.
			commitId := MCPRepositoryCommand new baseCommitIdOf: repository.
			repository forget.
			registration := self registrationAt: commitId.
			registration register.
			[
				self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
				self assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: repositoryName)) isNil.
				(self repositoryNamed: repositoryName) forget.

				registration workingCopy addPackageNamed: 'MCPLineEnds-A'.
				self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
				self assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: repositoryName)) equals: commitId.
				self assertSilentExportOf: repositoryName.
				self assertEmpty: (self uncommittedPathsIn: location) ] ensure: [ registration forget ] ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAttachReadsTheBaseFromTheRegistrationItReplaces [
	"An image lists Spec and NewTools without a location, at the commit it took. Only a commit the clone holds says where the packages come from."

	self withCheckoutDo: [ :repositoryName :location |
			| command commitId repository |
			repository := self repositoryNamed: repositoryName.
			command := MCPRepositoryCommand new.
			command readBaseCommitOf: repository from: { (self registrationAt: (String new: 40 withAll: $1)) }.
			self assert: (command baseCommitIdOf: repository) isNil.
			commitId := self git: 'rev-parse HEAD' in: location.
			command readBaseCommitOf: repository from: { (self registrationAt: commitId) }.
			self assert: (command baseCommitIdOf: repository) equals: commitId ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAttachTakesNoBaseFromACheckoutOfFewerPackages [
	"The only repository with a base was reloaded, and does not list the other package any more."

	self withOlderImageDo: [ :repositoryName :location |
			| second |
			second := self temporaryRepositoryLocationNamed: 'mcp-second'.
			self reloadOnlyAlphaThrough: repositoryName.
			self withCleanRepositoryNamed: 'mcp-second' location: second do: [
					self attachWorktreeOf: location named: 'mcp-second' at: second.
					self assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: 'mcp-second')) isNil ] ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testCommitsTakeOnlyWhatTheImageChanged [
	"One commit after the other, and one made elsewhere between them."

	self withOlderImageDo: [ :repositoryName :location |
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Eleven')).
			self assert: (self git: 'diff --name-only HEAD~1' in: location) equals: self alphaPath.
			self method: 'two' answering: '222' ofFile: (self betaFileIn: location).
			self commitAllIn: location message: 'Elsewhere'.
			self compile: 'one' answering: '12' in: 'MCPLineEndsAlpha'.
			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Twelve')).
			self assert: (self git: 'diff --name-only HEAD~1' in: location) equals: self alphaPath.
			self assert: ((self betaFileIn: location) contents includesSubstring: '222').
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testDiscardMakesHeadTheBase [

	self withOlderImageDo: [ :repositoryName :location |
			| result |
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			result := self callToolNamed: 'repository_change_discard' withArguments: { (#repository -> repositoryName) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self
				assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: repositoryName))
				equals: (self git: 'rev-parse HEAD' in: location).
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportFromANewerImageWritesOnlyWhatTheImageChanged [

	self withNewerImageDo: [ :repositoryName :location |
			self assertEmpty: (self changeListWarningsOf: repositoryName).
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location).

			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			self deny: (self resultIndicatesError: (self exportRepositoryNamed: repositoryName)).
			self assert: (self uncommittedPathsIn: location) equals: { self alphaPath }.
			self assert: ((self alphaFileIn: location) contents includesSubstring: '11').
			#( '22' 'probe' ) do: [ :each | self deny: ((self alphaFileIn: location) contents includesSubstring: each) description: each ] ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportOfAMethodBothSidesChangedRefusesUntilHeadIsAdopted [

	self withOlderImageDo: [ :repositoryName :location |
			| refused |
			self compile: 'two' answering: '3' in: 'MCPLineEndsAlpha'.
			refused := self exportRepositoryNamed: repositoryName.
			self assert: (self resultIndicatesError: refused).
			self assert: ((self errorFrom: refused) at: #errorCode) equals: 'RepositoryChangedOnBothSides'.
			self assert: ((self summaryFrom: refused) includesSubstring: 'MCPLineEndsAlpha>>two').
			self assert: (self changeListWarningsOf: repositoryName) size equals: 1.
			self assert: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Never made')).
			self assertEmpty: (self uncommittedPathsIn: location).

			self adoptHeadOf: repositoryName.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: { self alphaPath }.
			self deny: ((self alphaFileIn: location) contents includesSubstring: '22').
			self assert: ((self alphaFileIn: location) contents includesSubstring: 'probe') ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportRefusesAClassBelowARemovedOneSinceTheBase [

	self withCheckoutDo: [ :repositoryName :location |
			MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: location) of: (self repositoryNamed: repositoryName).
			self assertAClassBelowARemovedOneIsRefusedIn: repositoryName at: location ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportRefusesAMethodAddedToAClassTheFilesRemoved [
	"The method would have no class. Once adopted, the class is written whole."

	self withOlderImageDo: [ :repositoryName :location |
			| refused |
			(self alphaFileIn: location) delete.
			self commitAllIn: location message: 'Remove the class'.
			self compile: 'three' answering: '3' in: 'MCPLineEndsAlpha'.
			refused := self exportRepositoryNamed: repositoryName.
			self assert: ((self errorFrom: refused) at: #names) asArray equals: #( 'MCPLineEndsAlpha' ).
			self assertEmpty: (self uncommittedPathsIn: location).

			self adoptHeadOf: repositoryName.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: { self alphaPath }.
			#( '>> one' '>> three' ) do: [ :each |
				self assert: ((self alphaFileIn: location) contents includesSubstring: each) description: each ] ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportRefusesToRemoveAClassTheFilesAddedAMethodTo [
	"Another method of it is as the image had it, so that only the added one is in the way."

	self withCheckoutDo: [ :repositoryName :location |
			| refused |
			MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: location) of: (self repositoryNamed: repositoryName).
			self commitProbeOutsideTheImageTo: (self alphaFileIn: location).
			self removeClassNamed: 'MCPLineEndsAlpha'.
			refused := self exportRepositoryNamed: repositoryName.
			self assert: ((self errorFrom: refused) at: #names) asArray equals: #( 'MCPLineEndsAlpha>>probe' ).
			self assertEmpty: (self uncommittedPathsIn: location).

			self adoptHeadOf: repositoryName.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: { self alphaPath } ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportRefusesToUndoARevertOfItsOwnChange [

	self withOlderImageDo: [ :repositoryName :location |
			| refused |
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			self commitRepositoryNamed: repositoryName message: 'Eleven'.
			self revertHeadIn: location.
			refused := self exportRepositoryNamed: repositoryName.
			self assert: (self resultIndicatesError: refused).
			self assert: ((self summaryFrom: refused) includesSubstring: 'MCPLineEndsAlpha>>one').
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportRefusesWithoutTheCommitTheImageWasBuiltFrom [

	self withCheckoutDo: [ :repositoryName :location |
			| commitId refused |
			commitId := String new: 40 withAll: $1.
			MCPRepositoryCommand new keepBaseCommitId: commitId of: (self repositoryNamed: repositoryName).
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			refused := self exportRepositoryNamed: repositoryName.
			self assert: (self resultIndicatesError: refused).
			self assert: ((self errorFrom: refused) at: #errorCode) equals: 'RepositoryBaseCommitMissing'.
			self assert: ((self summaryFrom: refused) includesSubstring: 'git fetch origin ' , commitId).
			self assert: (self changeListWarningsOf: repositoryName) size equals: 1.
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportToASparseCheckoutKeepsTheOrderOfMethods [
	"The checkout left the file out, so only the commit says the order."

	self withCheckoutDo: [ :repositoryName :location |
			| file |
			file := self betaFileIn: location.
			self write: (self tonelSource: file contents withFirstTwoMethodsSwapped: true) to: file.
			self commitAllIn: location message: 'Keep the methods in another order'.
			self adoptHeadOf: repositoryName.
			MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: location) of: (self repositoryNamed: repositoryName).
			self git: 'sparse-checkout set --cone src/MCPLineEnds-A' in: location.
			self deny: file exists.
			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Eleven')).
			self assert: (self git: 'diff --numstat HEAD~1' in: location) equals: (String streamContents: [ :stream |
						 stream
							 << '1';
							 tab;
							 << '1';
							 tab;
							 << self betaPath ]) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportToASparseCheckoutWritesOnlyWhatTheImageChanged [
	"The directory of the second package is left out. Its files come from HEAD, and a commit takes the one the image changed."

	self withOlderImageDo: [ :repositoryName :location |
			self git: 'sparse-checkout set --cone src/MCPLineEnds-A' in: location.
			self deny: (self betaFileIn: location) exists.
			self assertSilentExportOf: repositoryName.
			self deny: (self betaFileIn: location) parent exists.

			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-B/MCPLineEndsBeta.class.st' ).
			self assert: ((self betaFileIn: location) contents includesSubstring: '22').
			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Eleven')).
			self assert: (self git: 'diff --name-only HEAD~1' in: location) equals: 'src/MCPLineEnds-B/MCPLineEndsBeta.class.st'.
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportWritesOnlyWhatTheImageChanged [
	"In a class others changed too, their methods stay, and the other package is not written."

	self withOlderImageDo: [ :repositoryName :location |
			| result |
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			result := self exportRepositoryNamed: repositoryName.
			self assert: ((self dataFrom: result) at: #written) asArray equals: { self alphaPath }.
			self assert: ((self summaryFrom: result) includesSubstring: 'not HEAD').
			self assert: (self uncommittedPathsIn: location) equals: { self alphaPath }.
			#( '11' '22' 'probe' ) do: [ :each |
				self assert: ((self alphaFileIn: location) contents includesSubstring: each) description: each ] ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportWritesTheClassesTheImageAddedAndRemoved [

	self withOlderImageDo: [ :repositoryName :location |
			[
				self createClassNamed: 'MCPLineEndsGamma' inPackageNamed: 'MCPLineEnds-B'.
				self assertSilentExportOf: repositoryName.
				self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-B/MCPLineEndsGamma.class.st' ) ] ensure: [
				self removeClassNamed: 'MCPLineEndsGamma' ].
			self adoptHeadOf: repositoryName.
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testExportsToASparseCheckoutGoOnFromAPartOfAPackage [
	"The first export leaves only the file it changed in a directory that git left out. The others of the package still count as HEAD holds them: a method of theirs that the image adds or changes is written."

	self withSparseCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: { self betaPath }.

			self compile: 'one' answering: '12' in: 'MCPLineEndsGamma'.
			self compile: 'three' answering: '3' in: 'MCPLineEndsGamma'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: {
					self betaPath.
					self gammaPath }.
			#( '^ 12' '^ 3' ) do: [ :each |
				self assert: ((location resolveString: self gammaPath) contents includesSubstring: each) description: each ].
			self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Both')).
			self assertEmpty: (self uncommittedPathsIn: location).
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testReloadMakesHeadTheBase [
	"The image holds HEAD after it, and an export then writes what changed since."

	self withOlderImageDo: [ :repositoryName :location |
			self assertReloadOf: repositoryName at: location bringsProbeTo: 'MCPLineEndsAlpha'.
			self
				assert: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: repositoryName))
				equals: (self git: 'rev-parse HEAD' in: location).
			self compile: 'two' answering: '3' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: { self alphaPath } ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testTheFilesASparseCheckoutLeftOutHoldNoOtherCode [

	self withSparseCheckoutDo: [ :repositoryName :location |
		self assertChangeListOf: repositoryName says: 'no uncommitted changes: the image matches its files and git sees none.' ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testWhatHeadBroughtWithoutTheImageIsSaid [
	"A pull moves HEAD away from the commit that Iceberg compares the image with, so nothing marks the package."

	self withCheckoutDo: [ :repositoryName :location |
		MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: location) of: (self repositoryNamed: repositoryName).
		self commitProbeOutsideTheImageTo: (self alphaFileIn: location).
		self
			assertChangeListOf: repositoryName
			says:
			'no uncommitted changes: its files hold all that the image changed and git sees none. The files hold other code than the image in MCPLineEnds-A, which an export leaves as it is.' ]
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> withNewerImageDo: aBlock [
	"The image was built from a commit that comes after HEAD: it changes a method of each class, adds one to the first, and adds a class."

	self withCheckoutDo: [ :repositoryName :location |
			[
				self createClassNamed: 'MCPLineEndsGamma' inPackageNamed: 'MCPLineEnds-B'.
				#( 'MCPLineEndsAlpha' 'MCPLineEndsBeta' ) do: [ :each | self compile: 'two' answering: '22' in: each ].
				self compile: 'probe' answering: '1' in: 'MCPLineEndsAlpha'.
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Newer')).
				MCPRepositoryCommand new
					keepBaseCommitId: (self git: 'rev-parse HEAD' in: location)
					of: (self repositoryNamed: repositoryName).
				self git: 'checkout --quiet HEAD~1' in: location.
				self adoptHeadOf: repositoryName.
				aBlock value: repositoryName value: location ] ensure: [ self removeClassNamed: 'MCPLineEndsGamma' ] ]
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> withOlderImageDo: aBlock [
	"The image was built from the first commit of the checkout. A second one, made elsewhere, changes a method of each class and adds one to the first. The image is told of HEAD, as an attached checkout tells it, and holds none of that."

	self withCheckoutDo: [ :repositoryName :location |
			MCPRepositoryCommand new keepBaseCommitId: (self git: 'rev-parse HEAD' in: location) of: (self repositoryNamed: repositoryName).
			self method: 'two' answering: '22' ofFile: (self alphaFileIn: location).
			self method: 'two' answering: '22' ofFile: (self betaFileIn: location).
			self commitProbeOutsideTheImageTo: (self alphaFileIn: location).
			self adoptHeadOf: repositoryName.
			aBlock value: repositoryName value: location ]
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> withOlderRegisteredImageDo: aBlock [
	"The image is older than HEAD, and only a registration of another name says the commit it was built from. The checkout is not attached yet. aBlock takes its name and location, and the name and location to give a second worktree of it."

	self withOlderImageDo: [ :repositoryName :location |
			| registration second |
			second := self temporaryRepositoryLocationNamed: 'mcp-second'.
			registration := self registrationAt: (MCPRepositoryCommand new baseCommitIdOf: (self repositoryNamed: repositoryName)).
			#( 'MCPLineEnds-A' 'MCPLineEnds-B' ) do: [ :each | registration workingCopy addPackageNamed: each ].
			(self repositoryNamed: repositoryName) forget.
			registration register.
			[
				self withCleanRepositoryNamed: 'mcp-second' location: second do: [
						aBlock valueWithArguments: {
								repositoryName.
								location.
								'mcp-second'.
								second } ] ] ensure: [ registration forget ] ]
]

{ #category : 'helpers' }
MCPExportSinceBaseTest >> withSparseCheckoutDo: aBlock [
	"The image was built from HEAD. The second package has two classes, and the checkout leaves out its directory."

	self withCheckoutDo: [ :repositoryName :location |
			[
				self createClassNamed: 'MCPLineEndsGamma' inPackageNamed: 'MCPLineEnds-B'.
				#( 'one' 'two' ) do: [ :each | self compile: each answering: '1' in: 'MCPLineEndsGamma' ].
				self deny: (self resultIndicatesError: (self commitRepositoryNamed: repositoryName message: 'Add a class')).
				MCPRepositoryCommand new
					keepBaseCommitId: (self git: 'rev-parse HEAD' in: location)
					of: (self repositoryNamed: repositoryName).
				self git: 'sparse-checkout set --cone src/MCPLineEnds-A' in: location.
				aBlock value: repositoryName value: location ] ensure: [ self removeClassNamed: 'MCPLineEndsGamma' ] ]
]
