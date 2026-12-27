"
What the repository tools do with an image older than its checkout, as one of Pharo is: exports write what the image changed since the commit it was built from, and nothing else. It takes from its superclass the checkouts and the calls, and none of its tests.
"
Class {
	#name : 'MCPExportSinceBaseTest',
	#superclass : 'MCPRepositoryHeadTest',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'helpers' }
MCPExportSinceBaseTest >> alphaPath [

	^ 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st'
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
MCPExportSinceBaseTest >> repositoryNamed: aRepositoryName [

	^ IceRepository repositories detect: [ :each | each name asString = aRepositoryName ]
]

{ #category : 'tests' }
MCPExportSinceBaseTest >> testAnImageLikeItsBaseWritesNothing [

	self withOlderImageDo: [ :repositoryName :location |
			self assertEmpty: (self changeListWarningsOf: repositoryName).
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location) ]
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
MCPExportSinceBaseTest >> testExportToASparseCheckoutWritesOnlyWhatTheImageChanged [
	"The directory of the second package is left out. Its files come from HEAD, and a commit takes the one the image changed."

	self withOlderImageDo: [ :repositoryName :location |
			self git: 'sparse-checkout set --no-cone /* !/src/MCPLineEnds-B/' in: location.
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
