"
What repository_reload does in a sparse checkout, and what an export writes after it. I take from my superclass the checkouts and the calls, and none of its tests.
"
Class {
	#name : 'MCPSparseReloadTest',
	#superclass : 'MCPExportSinceBaseTest',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'helpers' }
MCPSparseReloadTest >> assertReloadOf: aRepositoryName loads: packageNames leavingAlone: leftOutNames [

	| data result |
	result := self reload: aRepositoryName.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	data := self dataFrom: result.
	self assert: (data at: #packages ifAbsent: [ #(  ) ]) asArray equals: packageNames.
	self assert: (data at: #leftAlone ifAbsent: [ #(  ) ]) asArray equals: leftOutNames.
	leftOutNames do: [ :each |
		self assert: ((self summaryFrom: result) includesSubstring: each) description: (self summaryFrom: result) ].
	self deny: (MCPRepositoryCommand new referenceCommitLagsHeadIn: (self repositoryNamed: aRepositoryName))
]

{ #category : 'helpers' }
MCPSparseReloadTest >> leaveOutTheSecondPackageIn: aLocation [

	self git: 'sparse-checkout set --cone src/MCPLineEnds-A' in: aLocation.
	self deny: (self betaFileIn: aLocation) exists
]

{ #category : 'helpers' }
MCPSparseReloadTest >> reload: aRepositoryName [

	^ self callToolNamed: 'repository_reload' withArguments: { (#repository -> aRepositoryName) } asDictionary
]

{ #category : 'helpers' }
MCPSparseReloadTest >> sourceOf: aSelector in: aClassName [

	^ ((self classNamed: aClassName) >> aSelector) sourceCode
]

{ #category : 'tests' }
MCPSparseReloadTest >> testExportAfterAReloadKeepsWhatHeadChangedInAPackageLeftAlone [
	"The image is older there than HEAD, which it now refers to."

	self withCheckoutDo: [ :repositoryName :location |
			| refused |
			self method: 'two' answering: '22' ofFile: (self betaFileIn: location).
			self commitProbeOutsideTheImageTo: (self alphaFileIn: location).
			self leaveOutTheSecondPackageIn: location.
			self assertReloadOf: repositoryName loads: #( 'MCPLineEnds-A' ) leavingAlone: #( 'MCPLineEnds-B' ).
			self assert: ((self classNamed: 'MCPLineEndsAlpha') includesSelector: #probe).
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location).

			self compile: 'probe' answering: '3' in: 'MCPLineEndsAlpha'.
			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: {
					self alphaPath.
					self betaPath }.
			#( '11' '22' ) do: [ :each | self assert: ((self betaFileIn: location) contents includesSubstring: each) description: each ].

			self compile: 'two' answering: '4' in: 'MCPLineEndsBeta'.
			refused := self exportRepositoryNamed: repositoryName.
			self assert: ((self errorFrom: refused) at: #errorCode) equals: 'RepositoryChangedOnBothSides'.
			self assert: ((self errorFrom: refused) at: #names) asArray equals: #( 'MCPLineEndsBeta>>two' ) ]
]

{ #category : 'tests' }
MCPSparseReloadTest >> testReloadLeavesAloneAPackagePartlyOnDisk [
	"An export left one of its files in a directory that git left out. Loading it would remove the class of the other."

	self withSparseCheckoutDo: [ :repositoryName :location |
			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self betaFileIn: location) exists.
			self assertReloadOf: repositoryName loads: #( 'MCPLineEnds-A' ) leavingAlone: #( 'MCPLineEnds-B' ).
			self assert: ((self classNamed: 'MCPLineEndsGamma') includesSelector: #one).

			self compile: 'one' answering: '12' in: 'MCPLineEndsGamma'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: {
					self betaPath.
					self gammaPath } ]
]

{ #category : 'tests' }
MCPSparseReloadTest >> testReloadLeavesAloneEveryPackage [

	self withCheckoutDo: [ :repositoryName :location |
			self git: 'sparse-checkout set --cone docs' in: location.
			self assertReloadOf: repositoryName loads: #(  ) leavingAlone: #( 'MCPLineEnds-A' 'MCPLineEnds-B' ).
			self assertSilentExportOf: repositoryName.
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPSparseReloadTest >> testReloadLeavesAloneThePackagesLeftOut [
	"The image keeps such a package, with what it changed there, and an export brings no file back but the one it changed."

	self withCheckoutDo: [ :repositoryName :location |
			self leaveOutTheSecondPackageIn: location.
			self method: 'two' answering: '22' in: location.
			self compile: 'one' answering: '11' in: 'MCPLineEndsBeta'.
			self assertReloadOf: repositoryName loads: #( 'MCPLineEnds-A' ) leavingAlone: #( 'MCPLineEnds-B' ).
			self assert: ((self sourceOf: #two in: 'MCPLineEndsAlpha') includesSubstring: '22').
			self assert: ((self sourceOf: #one in: 'MCPLineEndsBeta') includesSubstring: '11').
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: {
					self alphaPath.
					self betaPath } ]
]

{ #category : 'tests' }
MCPSparseReloadTest >> testReloadLoadsAPackageOnceItsFilesAreBack [

	self withCheckoutDo: [ :repositoryName :location |
			self method: 'two' answering: '22' ofFile: (self betaFileIn: location).
			self commitProbeOutsideTheImageTo: (self alphaFileIn: location).
			self leaveOutTheSecondPackageIn: location.
			self assertReloadOf: repositoryName loads: #( 'MCPLineEnds-A' ) leavingAlone: #( 'MCPLineEnds-B' ).
			self deny: ((self sourceOf: #two in: 'MCPLineEndsBeta') includesSubstring: '22').

			self git: 'sparse-checkout add src/MCPLineEnds-B' in: location.
			self assertReloadOf: repositoryName loads: #( 'MCPLineEnds-A' 'MCPLineEnds-B' ) leavingAlone: #(  ).
			self assert: ((self sourceOf: #two in: 'MCPLineEndsBeta') includesSubstring: '22').
			self compile: 'two' answering: '4' in: 'MCPLineEndsBeta'.
			self assertSilentExportOf: repositoryName.
			self assert: (self uncommittedPathsIn: location) equals: { self betaPath } ]
]

{ #category : 'tests' }
MCPSparseReloadTest >> testReloadOfASparseCheckoutRefusesAPackageThatIsGone [

	self withCheckoutDo: [ :repositoryName :location |
			| result |
			self leaveOutTheSecondPackageIn: location.
			(self alphaFileIn: location) parent deleteAll.
			result := self reload: repositoryName.
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositorySourceMissing'.
			self assert: ((self errorFrom: result) at: #packages) asArray equals: #( 'MCPLineEnds-A' ).
			self assert: (self classNamed: 'MCPLineEndsAlpha') isNotNil ]
]
