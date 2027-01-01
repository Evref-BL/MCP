"
What the repository tools do once git has moved HEAD: nothing to say when the image holds what HEAD changed, and a refusal when it does not. It takes from its superclass the checkouts and the calls, and none of its tests.
"
Class {
	#name : 'MCPRepositoryHeadTest',
	#superclass : 'MCPToolRepositoryOperationTest',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'helpers' }
MCPRepositoryHeadTest >> alphaFileIn: aLocation [

	^ aLocation / 'src' / 'MCPLineEnds-A' / 'MCPLineEndsAlpha.class.st'
]

{ #category : 'private' }
MCPRepositoryHeadTest >> assertAClassBelowARemovedOneIsRefusedIn: repositoryName at: location [

	| betaFile |
	betaFile := self betaFileIn: location.
	self reparent: 'MCPLineEndsBeta' under: 'MCPLineEndsAlpha'.
	self removeClassNamed: 'MCPLineEndsAlpha'.
	{
		(self exportRepositoryNamed: repositoryName).
		(self commitRepositoryNamed: repositoryName message: 'Never made') } do: [ :refused |
			self assert: (self resultIndicatesError: refused).
			self assert: ((self errorFrom: refused) at: #errorCode) equals: 'RepositoryClassBelowRemovedClass'.
			self assert: ((self errorFrom: refused) at: #classes) asArray equals: #( 'MCPLineEndsBeta' ).
			self
				assert: ((self summaryFrom: refused) includesSubstring: 'superclass of MCPLineEndsBeta (MCPLineEndsAlpha)')
				description: (self summaryFrom: refused) ].
	self assertEmpty: (self uncommittedPathsIn: location).
	self assert: (self changeListWarningsOf: repositoryName) size equals: 1.

	self reparent: 'MCPLineEndsBeta' under: 'Object'.
	self assertEmpty: (self changeListWarningsOf: repositoryName).
	self deny: (self resultIndicatesError: (self exportRepositoryNamed: repositoryName)).
	self deny: (betaFile contents includesSubstring: 'Obsolete')
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> assertHead: aResult lacks: names [
	"The call was refused, and its message names what HEAD changed and the image lacks."

	self assert: (self resultIndicatesError: aResult).
	self assert: ((self errorFrom: aResult) at: #errorCode) equals: 'RepositoryReferenceBehindHead'.
	names do: [ :each | self assert: ((self summaryFrom: aResult) includesSubstring: each) description: (self summaryFrom: aResult) ]
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> assertReloadOf: aRepositoryName at: aLocation bringsProbeTo: aClassName [
	"Reload loads what HEAD brings, so the next export has nothing to undo and nothing to write."

	| result |
	result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> aRepositoryName) } asDictionary.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	self assert: ((self classNamed: aClassName) includesSelector: #probe).
	self assertSilentExportOf: aRepositoryName.
	self assertEmpty: (self uncommittedPathsIn: aLocation)
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> assertSilentExportOf: aRepositoryName [

	| result |
	result := self exportRepositoryNamed: aRepositoryName.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	self assertEmpty: (self warningsFrom: result)
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> betaFileIn: aLocation [

	^ aLocation / 'src' / 'MCPLineEnds-B' / 'MCPLineEndsBeta.class.st'
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> changeListWarningsOf: aRepositoryName [

	^ self warningsFrom:
		  (self callToolNamed: 'repository_change_list' withArguments: { (#repository -> aRepositoryName) } asDictionary)
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> method: aSelector answering: aString in: aLocation [

	self method: aSelector answering: aString ofFile: (self alphaFileIn: aLocation)
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> method: aSelector answering: aString ofFile: aClassFile [
	"Give that method of the class another answer in its file, as an edit made elsewhere would."

	| contents start |
	contents := aClassFile contents.
	start := contents findString: (String streamContents: [ :stream | stream << '>> ' << aSelector << ' [' ]).
	start := contents indexOf: $^ startingAt: start.
	self
		write: (String streamContents: [ :stream |
					 stream << (contents first: start) << ' ' << aString
					 << (contents allButFirst: (contents indexOf: Character lf startingAt: start) - 1) ])
		to: aClassFile
]

{ #category : 'private' }
MCPRepositoryHeadTest >> reparent: aClassName under: aSuperclassName [

	self deny: (self resultIndicatesError: (self callToolNamed: 'class_update' withArguments: {
					  (#name -> aClassName).
					  (#superclass -> aSuperclassName) } asDictionary))
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> revertHeadIn: aLocation [

	self git: '-c user.name=Tester -c user.email=tester@example.invalid revert --no-edit HEAD' in: aLocation
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testCommitAndDiscardTakeAHeadTheImageExported [
	"After a commit made with git, the next can be made with the tool, and discard brings back what HEAD holds."

	self withCheckoutDo: [ :repositoryName :location |
			| result |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self commitAllIn: location message: 'Ten'.
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			result := self commitRepositoryNamed: repositoryName message: 'Eleven'.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assertEmpty: (self uncommittedPathsIn: location).

			self compile: 'one' answering: '12' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self commitAllIn: location message: 'Twelve'.
			self compile: 'one' answering: '13' in: 'MCPLineEndsAlpha'.
			result := self callToolNamed: 'repository_change_discard' withArguments: { (#repository -> repositoryName) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assert: (((self classNamed: 'MCPLineEndsAlpha') >> #one) sourceCode includesSubstring: '12') ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testCommitOfAPackageTheImageLacksSaysSo [
	"The files hold a package that no commit holds, and that the image has in an older version. The commit takes it as it is. The next export would undo it, so the commit says so, and the export refuses. What the image changes in its own package since stays its own."

	self withCheckoutDo: [ :repositoryName :location |
			| result |
			self git: 'rm -r -q src/MCPLineEnds-B' in: location.
			self commitAllIn: location message: 'Remove the second package'.
			self adoptHeadOf: repositoryName.
			self git: 'checkout HEAD~1 -- src/MCPLineEnds-B' in: location.
			self method: 'one' answering: '100' ofFile: (self betaFileIn: location).
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.

			result := self commitRepositoryNamed: repositoryName message: 'Bring the second package back'.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assert: (self warningsFrom: result) size equals: 1.
			self assert: ((self warningsFrom: result) first includesSubstring: 'MCPLineEndsBeta>>one').
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			result := self exportRepositoryNamed: repositoryName.
			self assertHead: result lacks: #( 'MCPLineEndsBeta>>one' ).
			self deny: ((self summaryFrom: result) includesSubstring: 'MCPLineEndsAlpha').

			self compile: 'one' answering: '100' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st' ) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testCommitRefusesToUndoPackagesHeadAddsWithTheirDirectory [
	"The commit the image refers to has no sources. HEAD brings the packages, and the .project file that names their directory."

	self withCheckoutDo: [ :repositoryName :location |
			self write: 'Nothing yet' to: location / 'README.md'.
			self git: 'rm -r -q src .project' in: location.
			self commitAllIn: location message: 'Keep no source'.
			self removeRegisteredRepositoriesNamed: repositoryName.
			self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			self revertHeadIn: location.
			self commitProbeOutsideTheImageTo: (self betaFileIn: location).

			self assertHead: (self commitRepositoryNamed: repositoryName message: 'Never made') lacks: #( 'MCPLineEndsBeta>>probe' ).
			self assertEmpty: (self uncommittedPathsIn: location).
			self assertReloadOf: repositoryName at: location bringsProbeTo: 'MCPLineEndsBeta' ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterACommitOfOnePackageWarnsOfNothing [
	"Two packages exported together and committed one after the other, with an export or an adoption between."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self compile: 'one' answering: '10' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self git: 'add src/MCPLineEnds-A' in: location.
			self git: '-c user.name=Tester -c user.email=tester@example.invalid commit -m First' in: location.
			self adoptHeadOf: repositoryName.
			self commitAllIn: location message: 'Second'.
			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-B/MCPLineEndsBeta.class.st' ) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterACommitTakenBackWarnsOfNothing [
	"A soft reset moves HEAD and leaves the files as the image exported them."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self commitAllIn: location message: 'Ten'.
			self assertSilentExportOf: repositoryName.
			self git: 'reset --soft HEAD~1' in: location.
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st' ) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterAFileIsRestoredWarnsOfNothing [
	"Two packages exported together, one restored with git and only the other committed. No commit changed the restored one, so HEAD has nothing of it that the image lacks, however often it happens."

	self withCheckoutDo: [ :repositoryName :location |
			#( '10' '20' '30' ) do: [ :each |
					self compile: 'one' answering: each in: 'MCPLineEndsAlpha'.
					self compile: 'one' answering: each in: 'MCPLineEndsBeta'.
					self assertSilentExportOf: repositoryName.
					self git: 'checkout -- src/MCPLineEnds-B' in: location.
					self commitAllIn: location message: each.
					self assertEmpty: (self changeListWarningsOf: repositoryName) ].
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-B/MCPLineEndsBeta.class.st' ) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterAFirstCommitWithoutTheExportWarnsOfNothing [
	"The export was taken out of the files before anything was committed, so the first commit has nothing of it."

	| location |
	location := self temporaryRepositoryLocationNamed: 'MCPFirstCommit'.
	self withExportPackageNamed: 'MCPLineEnds-A' className: 'MCPLineEndsAlpha' do: [
			self withCleanRepositoryNamed: 'MCP First Commit' location: location do: [
					self compile: 'one' answering: '1' in: 'MCPLineEndsAlpha'.
					self
						createRepositoryNamed: 'MCP First Commit'
						location: location
						subdirectory: 'src'
						packages: #( 'MCPLineEnds-A' ).
					self assertSilentExportOf: 'MCP First Commit'.
					(location / 'src' / 'MCPLineEnds-A') deleteAll.
					self commitAllIn: location message: 'First'.
					self assertEmpty: (self changeListWarningsOf: 'MCP First Commit').
					self assertSilentExportOf: 'MCP First Commit' ] ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterAMethodIsRestoredWarnsOfNothing [
	"The commit holds another method of the same class: what no commit changed is told apart method by method."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self compile: 'two' answering: '20' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self method: 'one' answering: '1' in: location.
			self commitAllIn: location message: 'Twenty'.
			self assertEmpty: (self changeListWarningsOf: repositoryName).
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st' ) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterAStashWarnsOfNothing [
	"The stash takes the export out of the files, and the commit holds none of it."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self git: '-c user.name=Tester -c user.email=tester@example.invalid stash' in: location.
			self write: 'Read me' to: location / 'README.md'.
			self commitAllIn: location message: 'Add a README'.
			self assertEmpty: (self changeListWarningsOf: repositoryName).
			self assertSilentExportOf: repositoryName ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterAdoptingHeadWritesOverIt [
	"Adopting HEAD says that the image's version is the one to keep."

	self withCheckoutDo: [ :repositoryName :location |
			self commitProbeOutsideTheImageTo: (self alphaFileIn: location).
			self adoptHeadOf: repositoryName.
			self assertSilentExportOf: repositoryName.
			self deny: ((self alphaFileIn: location) contents includesSubstring: 'probe') ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterReloadingAnEditCommittedSinceWarnsOfNothing [
	"The image took the edit from the files before git committed it, and changed the method again."

	self withCheckoutDo: [ :repositoryName :location |
			| result |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self method: 'one' answering: '100' in: location.
			result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self commitAllIn: location message: 'A hundred'.
			self compile: 'one' answering: '101' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportAfterTheFirstCommitMadeWithGitWarnsOfNothing [

	| location |
	location := self temporaryRepositoryLocationNamed: 'MCPFirstCommit'.
	self withExportPackageNamed: 'MCPLineEnds-A' className: 'MCPLineEndsAlpha' do: [
			self withCleanRepositoryNamed: 'MCP First Commit' location: location do: [
					self compile: 'one' answering: '1' in: 'MCPLineEndsAlpha'.
					self
						createRepositoryNamed: 'MCP First Commit'
						location: location
						subdirectory: 'src'
						packages: #( 'MCPLineEnds-A' ).
					self assertSilentExportOf: 'MCP First Commit'.
					self commitAllIn: location message: 'First'.
					self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
					self assertSilentExportOf: 'MCP First Commit' ] ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportNamesAMethodBothSidesChanged [
	"The image and HEAD both changed the method since the last export: writing the image's would lose HEAD's."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'two' answering: '20' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self method: 'one' answering: '100' in: location.
			self commitAllIn: location message: 'A hundred'.
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self assertHead: (self exportRepositoryNamed: repositoryName) lacks: #( 'MCPLineEndsAlpha>>one,' ).
			self assert: ((self alphaFileIn: location) contents includesSubstring: '^ 100') ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportRefusesAClassBelowARemovedOne [
	"Pharo leaves the class below the obsolete copy of the removed one. Neither export nor commit writes that name, and the change list warns of it."

	self withCheckoutDo: [ :repositoryName :location | self assertAClassBelowARemovedOneIsRefusedIn: repositoryName at: location ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportRefusesToRestoreWhatHeadRemoved [

	self withCheckoutDo: [ :repositoryName :location |
			(self alphaFileIn: location) delete.
			self commitAllIn: location message: 'Remove the class'.
			self assertHead: (self exportRepositoryNamed: repositoryName) lacks: #( 'MCPLineEndsAlpha' ).
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportRefusesToUndoAPackageHeadAdds [
	"HEAD brings a package that the image has in an older version and that the repository does not register yet. Taking HEAD would register it, and writing it would undo what HEAD brings."

	self withCheckoutDo: [ :repositoryName :location |
			self git: 'rm -r -q src/MCPLineEnds-B' in: location.
			self commitAllIn: location message: 'Remove the second package'.
			self adoptHeadOf: repositoryName.
			self revertHeadIn: location.
			self commitProbeOutsideTheImageTo: (self betaFileIn: location).

			self assert: (self changeListWarningsOf: repositoryName) size equals: 1.
			self assert: ((self changeListWarningsOf: repositoryName) first includesSubstring: 'MCPLineEndsBeta>>probe').
			self assertHead: (self exportRepositoryNamed: repositoryName) lacks: #( 'MCPLineEndsBeta>>probe' ).
			self assertHead: (self commitRepositoryNamed: repositoryName message: 'Never made') lacks: #( 'MCPLineEndsBeta>>probe' ).
			self assertEmpty: (self uncommittedPathsIn: location).
			self assertReloadOf: repositoryName at: location bringsProbeTo: 'MCPLineEndsBeta' ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportRefusesToUndoARevert [
	"HEAD holds again what the image knew first, and no longer what it exported since."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self commitAllIn: location message: 'Ten'.
			self git: '-c user.name=Tester -c user.email=tester@example.invalid revert --no-edit HEAD' in: location.
			self assertHead: (self exportRepositoryNamed: repositoryName) lacks: #( 'MCPLineEndsAlpha>>one' ).
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportRefusesToUndoARevertFollowedByOtherCommits [
	"HEAD and the commit the image refers to hold the same method. Between them, one commit took what the image exported and another took it back."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self compile: 'one' answering: '10' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self git: 'checkout -- src/MCPLineEnds-B' in: location.
			self commitAllIn: location message: 'Ten'.
			self revertHeadIn: location.
			self commitProbeOutsideTheImageTo: (self betaFileIn: location).
			self method: 'two' answering: '200' in: location.
			self commitAllIn: location message: 'Two hundred'.

			self
				assertHead: (self exportRepositoryNamed: repositoryName)
				lacks: #( 'MCPLineEndsAlpha>>one, MCPLineEndsAlpha>>two, MCPLineEndsBeta>>probe, which' ).
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportRefusesToUndoWhatHeadChanged [
	"HEAD brings a method from elsewhere: export leaves the file as it is and names the method, and the change list warns of it."

	self withCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self assertSilentExportOf: repositoryName.
			self commitProbeOutsideTheImageTo: (self alphaFileIn: location).
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			self assertHead: (self exportRepositoryNamed: repositoryName) lacks: #( 'MCPLineEndsAlpha>>probe' ).
			self assertEmpty: (self uncommittedPathsIn: location).
			self assert: (self changeListWarningsOf: repositoryName) size equals: 1.
			self assert: ((self changeListWarningsOf: repositoryName) first includesSubstring: 'MCPLineEndsAlpha>>probe') ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportTakesAHeadWhoseChangesTheImageHolds [

	self withCheckoutDo: [ :repositoryName :location |
			self commitProbeOutsideTheImageTo: (self alphaFileIn: location).
			(self classNamed: 'MCPLineEndsAlpha')
				compile: 'probe
	^ 1'
				classified: 'probing'.
			self compile: 'two' answering: '20' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-B/MCPLineEndsBeta.class.st' ) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportTakesAPackageHeadAddsThatTheImageHolds [

	self withCheckoutDo: [ :repositoryName :location |
			self git: 'rm -r -q src/MCPLineEnds-B' in: location.
			self commitAllIn: location message: 'Remove the second package'.
			self adoptHeadOf: repositoryName.
			self revertHeadIn: location.
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location).
			self compile: 'one' answering: '10' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-B/MCPLineEndsBeta.class.st' ) ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportsCommittedWithGitWarnOfNothing [
	"Export, commit with git, change, and again: HEAD is what the image exported, so no call has anything to say of it."

	self withCheckoutDo: [ :repositoryName :location |
			#( '10' '20' '30' '40' '50' ) do: [ :each |
					self compile: 'one' answering: each in: 'MCPLineEndsAlpha'.
					self assertSilentExportOf: repositoryName.
					self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st' ).
					self commitAllIn: location message: each.
					self assertEmpty: (self changeListWarningsOf: repositoryName).
					self assertEmpty: (self changeListPathsOf: repositoryName) ] ]
]

{ #category : 'tests' }
MCPRepositoryHeadTest >> testExportsOfACommentWithLineFeedsWarnOfNothing [
	"A comment set from code can end its lines in any way. The files give it back with the line ends of the image."

	self withCheckoutDo: [ :repositoryName :location |
			{
				(String lf -> '10').
				(String crlf -> '20').
				(String cr -> '30') } do: [ :each |
					(self classNamed: 'MCPLineEndsAlpha') comment: ('Line {1}{2}ends as code left it' format: {
								 each value.
								 each key }).
					self assertSilentExportOf: repositoryName.
					self commitAllIn: location message: 'Comment'.
					self assertEmpty: (self changeListWarningsOf: repositoryName).
					self compile: 'one' answering: each value in: 'MCPLineEndsBeta'.
					self assertSilentExportOf: repositoryName.
					self assert: (self uncommittedPathsIn: location) equals: #( 'src/MCPLineEnds-B/MCPLineEndsBeta.class.st' ) ] ]
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> withCheckoutDo: aBlock [

	self withCommittedCheckoutEndingLinesWith: String lf do: aBlock
]
