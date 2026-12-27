"
What the repository tools do once git has moved HEAD: nothing to say when the image holds what HEAD changed, and a refusal when it does not. It takes from its superclass the checkouts and the calls, and none of its tests.
"
Class {
	#name : 'MCPRepositoryHeadTest',
	#superclass : 'MCPToolRepositoryOperationTest',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'helpers' }
MCPRepositoryHeadTest >> alphaFileIn: aLocation [

	^ aLocation / 'src' / 'MCPLineEnds-A' / 'MCPLineEndsAlpha.class.st'
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> assertHead: aResult lacks: names [
	"The call was refused, and its message names what HEAD changed and the image lacks."

	self assert: (self resultIndicatesError: aResult).
	self assert: ((self errorFrom: aResult) at: #errorCode) equals: 'RepositoryReferenceBehindHead'.
	names do: [ :each | self assert: ((self summaryFrom: aResult) includesSubstring: each) description: (self summaryFrom: aResult) ]
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> assertSilentExportOf: aRepositoryName [

	| result |
	result := self exportRepositoryNamed: aRepositoryName.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	self assertEmpty: (self warningsFrom: result)
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> changeListWarningsOf: aRepositoryName [

	^ self warningsFrom:
		  (self callToolNamed: 'repository_change_list' withArguments: { (#repository -> aRepositoryName) } asDictionary)
]

{ #category : 'helpers' }
MCPRepositoryHeadTest >> method: aSelector answering: aString in: aLocation [
	"Give that method of MCPLineEndsAlpha another answer in its file, as an edit made elsewhere would."

	| contents file start |
	file := self alphaFileIn: aLocation.
	contents := file contents.
	start := contents findString: (String streamContents: [ :stream | stream << '>> ' << aSelector << ' [' ]).
	start := contents indexOf: $^ startingAt: start.
	self
		write: (String streamContents: [ :stream |
					 stream << (contents first: start) << ' ' << aString
					 << (contents allButFirst: (contents indexOf: Character lf startingAt: start) - 1) ])
		to: file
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
MCPRepositoryHeadTest >> testExportRefusesToRestoreWhatHeadRemoved [

	self withCheckoutDo: [ :repositoryName :location |
			(self alphaFileIn: location) delete.
			self commitAllIn: location message: 'Remove the class'.
			self assertHead: (self exportRepositoryNamed: repositoryName) lacks: #( 'MCPLineEndsAlpha' ).
			self assertEmpty: (self uncommittedPathsIn: location) ]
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

{ #category : 'helpers' }
MCPRepositoryHeadTest >> withCheckoutDo: aBlock [

	self withCommittedCheckoutEndingLinesWith: String lf do: aBlock
]
