"
Tests the repository tools, on checkouts and Iceberg registrations each test makes and removes.
"
Class {
	#name : 'MCPToolRepositoryOperationTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'private - calling' }
MCPToolRepositoryOperationTest >> adoptHeadOf: aRepositoryName [

	| result |
	result := self callToolNamed: 'repository_head_adopt' withArguments: { (#repository -> aRepositoryName) } asDictionary.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result)
]

{ #category : 'asserting' }
MCPToolRepositoryOperationTest >> assertALoadOfVersionOneLeavesProject: aProjectName at: aLocation [
	"A Metacello load of version 1 of the project over its checkout, registered at version 2, gets version 1 and leaves the checkout as it is, with its uncommitted file. A reload then brings version 2 back, and drops a change that only the image holds, as the warning says."

	| baselineName branch code head notes result |
	baselineName := 'BaselineOf' , aProjectName.
	notes := aLocation / 'notes.txt'.
	self write: 'uncommitted' to: notes.
	branch := self git: 'symbolic-ref --short HEAD' in: aLocation.
	head := self git: 'rev-parse HEAD' in: aLocation.
	self removeClassNamed: baselineName.
	self removePackageNamed: baselineName.

	code := 'Metacello new baseline: ''{1}''; repository: ''github://mcp-tests/{1}:v1/src''; load' format: { aProjectName }.
	result := self callToolNamed: 'evaluate' withArguments: { (#code -> code) } asDictionary.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	self deny: ((self classNamed: baselineName) includesSelector: #version).
	self assertCollection: (self warningsFrom: result) includesAll: { (String streamContents: [ :stream |
				 stream << 'MCPCheckoutLeftInPlace: The load read v1 of ' << aProjectName << ' from Git, and the checkout stays on ' << branch
				 << ' in ' << aLocation fullName
				 <<
				 '. The packages it loaded are those of v1, not of the checkout''s files: an export would write them over the files. Before you work on that project again, load the files with repository_reload: loading its baseline is not enough. The reload drops the changes that only the image holds, so first read the source of those you want to keep, and compile them again after it.' ]) }.
	self assert: (self git: 'symbolic-ref --short HEAD' in: aLocation) equals: branch.
	self assert: (self git: 'rev-parse HEAD' in: aLocation) equals: head.
	self assert: notes contents equals: 'uncommitted'.

	(self classNamed: baselineName) compile: 'inTheImageOnly ^ 1' classified: 'accessing'.
	result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> aProjectName) } asDictionary.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	self assert: ((self classNamed: baselineName) includesSelector: #version).
	self deny: ((self classNamed: baselineName) includesSelector: #inTheImageOnly)
]

{ #category : 'private - line endings' }
MCPToolRepositoryOperationTest >> assertLinesOf: aFileReference endWith: aLineEnding [

	| contents |
	contents := aFileReference contents.
	self assert: contents equals: (contents withLineEndings: aLineEnding)
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> attachReadmeOnlyCheckoutNamed: aRepositoryName location: aLocation [
	"A checkout whose one commit holds a README, as a forge makes a repository, attached before anything says where its sources are."

	| result |
	self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: aLocation pathString).
	self write: 'A project' to: aLocation / 'README.md'.
	self commitAllIn: aLocation message: 'Add a README'.
	result := self attachRepositoryNamed: aRepositoryName location: aLocation pathString packages: #(  ).
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result)
]

{ #category : 'private - calling' }
MCPToolRepositoryOperationTest >> attachRepositoryNamed: aRepositoryName location: aLocationString packages: packageNames [

	^ self callToolNamed: 'repository_attach' withArguments: {
			  (#repository -> aRepositoryName).
			  (#location -> aLocationString).
			  (#packages -> packageNames) } asDictionary
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> changeListNamesUnder: aKey of: aRepositoryName [

	| result |
	result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> aRepositoryName) } asDictionary.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	^ ((self dataFrom: result) at: aKey ifAbsent: [ #(  ) ]) asArray
]

{ #category : 'private - line endings' }
MCPToolRepositoryOperationTest >> changeListPathsOf: aRepositoryName [

	^ self changeListNamesUnder: #modifiedPaths of: aRepositoryName
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> commitAllIn: aRepositoryLocation message: aMessage [

	self shellCommand:
		(String streamContents: [ :stream | stream << 'git -C ' << (self shellQuote: aRepositoryLocation pathString) << ' add .' ]).
	self shellCommand: (String streamContents: [ :stream |
				 stream << 'git -C ' << (self shellQuote: aRepositoryLocation pathString) << ' -c user.name=' << (self shellQuote: 'MCP Test')
				 << ' -c user.email=' << (self shellQuote: 'mcp-test@example.com') << ' commit -m ' << (self shellQuote: aMessage) ])
]

{ #category : 'private - calling' }
MCPToolRepositoryOperationTest >> commitCheckoutNamed: aRepositoryName at: aLocation holding: aPackageName [
	"A checkout with .project and one commit holding the package under src, left unregistered."

	self
		createRepositoryNamed: aRepositoryName
		location: aLocation
		subdirectory: 'src'
		packages: { aPackageName }.
	self exportRepositoryNamed: aRepositoryName.
	self commitRepositoryNamed: aRepositoryName message: 'Hold the package'.
	self removeRegisteredRepositoriesNamed: aRepositoryName
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> commitProbeOutsideTheImageTo: aClassFile [
	"Add a method to the class's file and commit it with git, as a commit made outside the image would. Its category is spelled as the file spells the others: Pharo 12 and before write a symbol."

	| category source |
	source := aClassFile contents.
	category := (source includesSubstring: '#category : #')
		            ifTrue: [ #probing ]
		            ifFalse: [ 'probing' ].
	self
		write: (String streamContents: [ :stream |
					 stream << source << String lf << '{ #category : ' << category printString << ' }' << String lf
					 << (aClassFile basename copyUpTo: $.) << ' >> probe [' << String lf << String tab << '^ 1' << String lf << ']' << String lf ])
		to: aClassFile.
	self commitAllIn: aClassFile parent parent parent message: 'Add probe outside the image'
]

{ #category : 'private - calling' }
MCPToolRepositoryOperationTest >> commitRepositoryNamed: aRepositoryName message: aMessage [

	^ self callToolNamed: 'repository_commit' withArguments: {
			  (#repository -> aRepositoryName).
			  (#message -> aMessage) } asDictionary
]

{ #category : 'private - classes' }
MCPToolRepositoryOperationTest >> compile: aSelector answering: anExpression in: aClassName [

	(self classNamed: aClassName)
		compile: (String streamContents: [ :stream |
					 stream
						 << aSelector;
						 cr;
						 tab;
						 << '^ ';
						 << anExpression ])
		classified: 'accessing'
]

{ #category : 'private - classes' }
MCPToolRepositoryOperationTest >> createClassNamed: aClassName inPackageNamed: aPackageName [

	^ self buildClassWith: ((self classCreationNamed: aClassName superclassName: 'Object')
			   packageName: aPackageName;
			   tag: 'Generated';
			   yourself)
]

{ #category : 'private - calling' }
MCPToolRepositoryOperationTest >> createRepositoryNamed: aRepositoryName location: aLocation subdirectory: aSubdirectory packages: packageNames [
	"Create the repository through the tool and fail the test if it refuses; a nil subdirectory keeps the sources at the root."

	| arguments result |
	arguments := Dictionary new
		             at: #repository put: aRepositoryName;
		             at: #location put: aLocation pathString;
		             at: #packages put: packageNames;
		             yourself.
	aSubdirectory ifNotNil: [ arguments at: #subdirectory put: aSubdirectory ].
	result := self callToolNamed: 'repository_create' withArguments: arguments.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
	^ result
]

{ #category : 'private - compatibility' }
MCPToolRepositoryOperationTest >> currentTonelFormatNamesPackages [
	"Tonel 3, the format Pharo writes by default from 12 on, names the package of a class. Pharo 11 writes Tonel 1.0 by default, and Pharo 10 knows no other version, neither of which does."

	^ (TonelWriter class canUnderstand: #defaultVersion) and: [ TonelWriter defaultVersion asNumber >= 3 ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> deleteDirectoryIfExists: aFileReference [

	aFileReference exists ifTrue: [ aFileReference deleteAll ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> deleteTemporaryMetadataRepositoryFor: aRepository [

	| location |
	location := aRepository location asFileReference.
	(location basename beginsWith: 'mcp-test-repository-metadata-') ifFalse: [ ^ self ].
	location exists ifTrue: [ location deleteAll ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> directChildNamesOf: aFileReference [

	^ aFileReference exists
		  ifTrue: [ aFileReference children collect: [ :each | each basename ] ]
		  ifFalse: [ #(  ) ]
]

{ #category : 'private - line endings' }
MCPToolRepositoryOperationTest >> endLinesOf: aFileReference with: aLineEnding [

	| contents |
	contents := aFileReference contents withLineEndings: aLineEnding.
	aFileReference ensureDelete.
	aFileReference binaryWriteStreamDo: [ :stream | stream nextPutAll: contents utf8Encoded ]
]

{ #category : 'private - calling' }
MCPToolRepositoryOperationTest >> exportRepositoryNamed: aRepositoryName [

	^ self callToolNamed: 'repository_export' withArguments: { (#repository -> aRepositoryName) } asDictionary
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> filePathsIn: aLocation [
	"Every file of the checkout outside .git, from its root, as export names them."

	| root |
	root := aLocation asFileReference.
	^ ((root allFiles collect: [ :each | (each path relativeTo: root path) segments ])
		   reject: [ :segments | segments first = '.git' ]
		   thenCollect: [ :segments | '/' join: segments ]) asArray sort
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> git: arguments in: aLocation [
	"The trimmed output of git run in aLocation; the test fails if git does."

	^ (self shellOutput:
		   (String streamContents: [ :stream | stream << 'git -C ' << (self shellQuote: aLocation pathString) << ' ' << arguments ]))
		  trimBoth
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> isRegistered: aRepositoryName [

	^ IceRepository repositories anySatisfy: [ :each | each name asString = aRepositoryName ]
]

{ #category : 'private - line endings' }
MCPToolRepositoryOperationTest >> lineEndingsDo: aBlock [

	{
		String lf.
		String crlf } do: aBlock
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> newTestRepositoryNamed: aRepositoryName [

	| location repository |
	location := FileLocator temp asFileReference / ('mcp-test-repository-metadata-' , UUID new asString).
	location ensureCreateDirectory.
	MCPTestGitRepositoryFixture writeConfig: MCPTestGitRepositoryFixture standardConfig in: location.
	self shellCommand: 'git init --quiet ' , (self shellQuote: location pathString).
	repository := MCPTestIceRepository named: aRepositoryName location: location.
	repository remoteNames: #( 'origin' ).
	^ repository
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> packageNamesIn: aRepository [

	^ aRepository workingCopy packageNames asArray sort
]

{ #category : 'private - calling' }
MCPToolRepositoryOperationTest >> refusedCreateNamed: aRepositoryName location: aLocationString [
	"Ask create for a repository with no packages, and fail the test unless it refuses."

	| result |
	result := self callToolNamed: 'repository_create' withArguments: {
			          (#repository -> aRepositoryName).
			          (#location -> aLocationString) } asDictionary.
	self assert: (self resultIndicatesError: result) description: 'create should have refused'.
	^ result
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> removeRegisteredRepositoriesNamed: aRepositoryName [

	| registry repositories |
	registry := IceRepository registry.
	repositories := registry select: [ :each | each name asString = aRepositoryName ].
	repositories do: [ :each | registry remove: each ifAbsent: [ ] ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> searchMetadataByToolName [

	| metadata |
	metadata := Dictionary new.
	self toolRegistry tools do: [ :tool | metadata at: tool name put: tool searchMetadata ].
	^ metadata
]

{ #category : 'private - calling' }
MCPToolRepositoryOperationTest >> searchRepositoriesWith: someArguments [

	| request result tool |
	tool := MCPToolSearchRepositories new.
	request := tool requestFromToolCallArguments: someArguments.
	result := tool executeWithRequest: request.
	^ result asJRPCJSON
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> shellCommand: aCommandString [

	self shellOutput: aCommandString
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> shellOutput: aCommandString [
	"What the command writes; the test fails if the command does."

	| result |
	result := MCPShell current resultOf: aCommandString.
	self assert: (result at: #status) = 0 description: (result at: #output).
	^ result at: #output
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> shellQuote: aString [

	^ MCPShell current quote: aString
]

{ #category : 'running' }
MCPToolRepositoryOperationTest >> tearDown [

	OSPlatform current isWindows ifTrue: [ self deleteDirectoryIfExists: self temporaryRepositoryRoot ].
	super tearDown
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> temporaryRepositoryLocationNamed: aName [

	^ self temporaryRepositoryRoot / aName
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> temporaryRepositoryRoot [
	"Where the tests make their checkouts. Windows limits the length of a path, and the image's directory can take most of it: there it is a directory of the temporary one, whose name each image has for itself."

	OSPlatform current isWindows ifFalse: [ ^ FileLocator imageDirectory asFileReference ].
	^ FileLocator temp asFileReference / ('mcp-' , (FileLocator imageDirectory fullName hash printStringBase: 36))
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAClassOfTwoNamesIsNoChange [

	self withClassOfTwoNamesInFilesDo: [ :repositoryName :location |
			self assertEmpty: (self changeListNamesUnder: #imageModifiedPackages of: repositoryName).
			self
				assert: (self summaryFrom: (self exportRepositoryNamed: repositoryName))
				equals: 'Exported repository ' , repositoryName , ': nothing to write, its files already hold what the image has.'.
			self assertEmpty: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAClassTheFilesDefineHasTheNameTheyGiveIt [
	"The image can know another class by that name, as Pharo does for a class it renamed. The files then define a class of their own, not an extension of the other."

	self withClassOfTwoNamesInFilesDo: [ :repositoryName :location |
			| command defined extension |
			command := MCPRepositoryCommand new.
			extension := ((MCPackage named: 'MCPTwoNamesPackage') snapshot definitions select: [ :each | each isMethodDefinition ])
				             collect: [ :each | command definition: each inClassNamed: #MCPTwoNamesOld ].
			self assert: extension size equals: 2.
			(command snapshotToLoadFrom: (MCSnapshot fromDefinitions: extension)) definitions do: [ :each |
				self assert: each className equals: #MCPTwoNamesNew ].
			defined := (self classNamed: 'MCPTwoNamesOther') asClassDefinition copy
				           instVarNamed: #name put: #MCPTwoNamesOld;
				           yourself.
			(command snapshotToLoadFrom: (MCSnapshot fromDefinitions: (extension copyWith: defined))) definitions do: [ :each |
				self assert: each className equals: #MCPTwoNamesOld ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testACreatedRepositoryReattachesWithItsPackages [
	"Once exported and committed, a repository create made is attached again with the packages its files hold, read in Tonel. Once where the location did not exist, once where it was an empty Git repository."

	| location packageName repositoryName |
	repositoryName := 'MCP Create Reattach Test'.
	packageName := 'MCPToolRepositoryOperationReattachPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReattach'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationReattachClass' do: [
			{
				[ ].
				[ self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString) ] } do: [ :prepareLocation |
					self withCleanRepositoryNamed: repositoryName location: location do: [
							| repository result |
							prepareLocation value.
							self
								createRepositoryNamed: repositoryName
								location: location
								subdirectory: 'src'
								packages: { packageName }.
							result := self exportRepositoryNamed: repositoryName.
							self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
							result := self commitRepositoryNamed: repositoryName message: 'Hold the package'.
							self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
							self removeRegisteredRepositoriesNamed: repositoryName.
							result := self callToolNamed: 'repository_attach' withArguments: {
									          (#repository -> repositoryName).
									          (#location -> location pathString) } asDictionary.
							self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
							repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
							self assert: (self packageNamesIn: repository) equals: { packageName }.
							self assert: repository properties writerClass id asString equals: 'tonel' ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAGitThatFailsNeverReadsAsNoChange [
	"A damaged index stops git status, and nothing else. What the image has changed can still be answered; what git sees cannot."

	| result |
	self withCommittedCheckoutEndingLinesWith: String lf do: [ :repositoryName :location |
			self write: 'damaged' to: location / '.git' / 'index'.
			result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self deny: ((self summaryFrom: result) includesSubstring: 'no uncommitted changes').
			self assert: ((self warningsFrom: result) anySatisfy: [ :each |
					 each beginsWith: 'Git failed in this checkout, so what it holds uncommitted is unknown: ' ]).

			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			result := self exportRepositoryNamed: repositoryName.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assert: (((self dataFrom: result) at: #written) includes: 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st').
			self assert: ((self warningsFrom: result) anySatisfy: [ :each | each beginsWith: 'Git failed in this checkout' ]).

			result := self commitRepositoryNamed: repositoryName message: 'Never made'.
			self assert: (self resultIndicatesError: result).
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'statusGitCommandFailed' ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testALoadAfterAReloadKeepsTheVersionOfTheCheckout [
	"Version 1 was loaded from GitHub, and the reload brought version 2 of the checkout. A load that keeps what the image holds does not bring version 1 back, and one from the checkout meets no conflict."

	self withCheckoutOfTwoVersionsOfProject: 'MCPReloadedLoadTest' do: [ :location |
			| baselineName load urlOfCheckout |
			baselineName := 'BaselineOfMCPReloadedLoadTest'.
			load := [ :url :options |
				        | result |
				        result := self
					                  callToolNamed: 'evaluate'
					                  withArguments:
						                  { (#code -> ('Metacello new baseline: ''MCPReloadedLoadTest''; repository: ''{1}''; {2} load' format: {
								                    url.
								                    options })) } asDictionary.
				        self deny: (self resultIndicatesError: result) description: (self summaryFrom: result) ].
			self removeClassNamed: baselineName.
			self removePackageNamed: baselineName.
			load value: 'github://mcp-tests/MCPReloadedLoadTest:v1/src' value: ''.
			self deny: ((self classNamed: baselineName) includesSelector: #version).
			self deny: (self resultIndicatesError:
					 (self callToolNamed: 'repository_reload' withArguments: { (#repository -> 'MCPReloadedLoadTest') } asDictionary)).
			self assert: ((self classNamed: baselineName) includesSelector: #version).

			urlOfCheckout := 'tonel://' , ((location / 'src') pathString copyReplaceAll: '\' with: '/').
			{ 'onConflictUseLoaded;'. '' } do: [ :options |
					load value: urlOfCheckout value: options.
					self assert: ((self classNamed: baselineName) includesSelector: #version) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testALoadFindsAnOlderVersionsSourcesWithoutAProjectFile [
	"The load names the directory in its URL, which Iceberg does not hand over, so the package is looked for in the commit. In two directories, there is no telling which is meant."

	| location packageName repository repositoryName |
	repositoryName := 'MCP Attach Undeclared Sources Test'.
	packageName := 'MCPToolRepositoryOperationUndeclaredSourcesPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestUndeclaredSources'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationUndeclaredSourcesClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self commitCheckoutNamed: repositoryName at: location holding: packageName.
					self git: 'branch latest' in: location.
					(location / 'code') ensureCreateDirectory.
					self git: 'mv src code/pharo' in: location.
					(location / '.project') delete.
					self commitAllIn: location message: 'Older sources'.
					self git: 'tag v1' in: location.
					location / 'code' / 'pharo' copyAllTo: location / 'copy'.
					self commitAllIn: location message: 'Twice the sources'.
					self git: 'tag v2' in: location.
					self git: 'checkout latest' in: location.
					self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: repository subdirectory equals: 'src'.

					self assert: ((repository metacelloAdapter: 'v1') packageNamed: packageName) package name equals: packageName.
					self
						should: [ (repository metacelloAdapter: 'v2') packageNamed: packageName ]
						raise: NotFound
						whoseDescriptionIncludes:
						packageName , ', which v2 of ' , repositoryName , ' holds in several directories: code/pharo, copy'
						description: 'It names the directories' ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testALoadOfAConflictingVersionTakesWhatItsErrorSays [
	"Version 2 is held, and version 1 comes from a Git worktree of the same clone. The call the error names loads version 1, its baseline too."

	| baselineName code load result |
	self withCheckoutOfTwoVersionsOfProject: 'MCPConflictLoadTest' do: [ :location |
			baselineName := 'BaselineOfMCPConflictLoadTest'.
			self git: 'worktree add v1 v1' in: location.
			self removeClassNamed: baselineName.
			self removePackageNamed: baselineName.
			load := [ :directory :options |
				        code := 'Metacello new baseline: ''MCPConflictLoadTest''; repository: ''tonel://{1}''; {2} load' format: {
						                (directory / 'src') pathString.
						                options }.
				        self callToolNamed: 'evaluate' withArguments: { (#code -> code) } asDictionary ].
			self deny: (self resultIndicatesError: (load value: location value: '')).
			self assert: ((self classNamed: baselineName) includesSelector: #version).

			result := load value: location / 'v1' value: ''.
			self assert: ((self errorFrom: result) at: #errorClass) equals: 'MetacelloConflictingProjectError'.

			result := load value: location / 'v1' value: 'onConflictUseIncoming; ignoreImage; get;'.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self deny: ((self classNamed: baselineName) includesSelector: #version) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testALoadOfAnotherVersionLeavesACreatedCheckoutWhereItIs [
	"A repository repository_create started is the user's own, as an attached one is."

	self
		withCheckoutOfTwoVersionsOfProject: 'MCPCreatedLoadTest'
		do: [ :location | self assertALoadOfVersionOneLeavesProject: 'MCPCreatedLoadTest' at: location ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testALoadOfAnotherVersionLeavesAnAttachedCheckoutWhereItIs [
	"A load reads the version it names from its commit. The checkout keeps its branch, its commits and its uncommitted changes, and evaluate says that the image has another version than the files."

	self withCheckoutOfTwoVersionsOfProject: 'MCPAttachedLoadTest' do: [ :location |
			self removeRegisteredRepositoriesNamed: 'MCPAttachedLoadTest'.
			self deny:
				(self resultIndicatesError: (self attachRepositoryNamed: 'MCPAttachedLoadTest' location: location pathString packages: #(  ))).
			self assertALoadOfVersionOneLeavesProject: 'MCPAttachedLoadTest' at: location ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testALoadReadsAVersionThatKeptItsSourcesElsewhere [

	| location notes packageName repository repositoryName |
	repositoryName := 'MCP Attach Moved Sources Test'.
	packageName := 'MCPToolRepositoryOperationMovedSourcesPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestMovedSources'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationMovedSourcesClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self commitCheckoutNamed: repositoryName at: location holding: packageName.
					self git: 'tag v1' in: location.
					self git: 'mv src code' in: location.
					notes := location / '.project'.
					self write: (notes contents copyReplaceAll: '''src''' with: '''code''') to: notes.
					self commitAllIn: location message: 'Move the sources'.
					self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: repository subdirectory equals: 'code'.

					self assert: ((repository metacelloAdapter: 'v1') packageNamed: packageName) package name equals: packageName.
					self should: [ (repository metacelloAdapter: 'v1') packageNamed: 'MCPToolRepositoryOperationNoSuchPackage' ] raise: NotFound whoseDescriptionIncludes: 'MCPToolRepositoryOperationNoSuchPackage, which v1 of ' description: 'It names the version' ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAWarningOfGitIsNoPath [
	"Git cannot read a .gitignore that is a directory: where it says so, it still answers what is uncommitted."

	self withCommittedCheckoutEndingLinesWith: String lf do: [ :repositoryName :location |
			| result |
			(location / '.gitignore') ensureCreateDirectory.
			self assertEmpty: (self changeListPathsOf: repositoryName).
			result := self exportRepositoryNamed: repositoryName.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self deny: ((self textFrom: result) includesSubstring: 'gitignore') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadAdoptsRepositoryHeadAndReportsBeforeAfterModifiedPackages [
	"Adopting recomputes the marks against HEAD: a package whose image holds what HEAD holds loses its mark, one whose image differs keeps it."

	| data repository result |
	repository := self newTestRepositoryNamed: 'MCP Adopt Head Test Repository'.
	repository headCommitId: 'head-2'.
	repository headDescription: 'main'.
	repository modifiedPackageNames: #( 'MCP' 'MCP-Tests' ).
	repository workingCopy referenceCommit: (MCPTestRepositoryCommit id: 'head-1').
	repository workingCopy packageNamesDifferingFromReference: #( 'MCP-Tests' ).
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_head_adopt' withArguments: {
					          (#repository -> repository name).
					          (#branch -> 'main') } asDictionary.
			data := self dataFrom: result.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assert: (repository modifiedPackages collect: [ :each | each name ] as: Array) equals: #( 'MCP-Tests' ).
			self assert: repository workingCopy referenceCommit id equals: 'head-2'.
			self
				assert: (self summaryFrom: result)
				equals:
				'Repository MCP Adopt Head Test Repository now refers to HEAD head-2 on branch main, and no longer marks MCP as modified. It marks MCP-Tests as modified: the image differs from HEAD there.'.
			self assertCollection: data keys hasSameElements: #( unmarkedPackages modifiedPackages ).
			self assert: (data at: #unmarkedPackages) equals: #( 'MCP' ).
			self assert: (data at: #modifiedPackages) equals: #( 'MCP-Tests' ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadAndReloadKeepTheSourceDirectoryAttachWasGiven [
	"The .project at HEAD names src, and the repository was attached with the other source directory. It stays there when git moves HEAD, so that the next export still writes its packages."

	| location repository repositoryName result |
	repositoryName := 'MCP Keep Source Directory Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestKeepSourceDirectory'.
	self withTwoSourceDirectoriesIn: location repositoryNamed: repositoryName do: [
			self removeRegisteredRepositoriesNamed: repositoryName.
			self callToolNamed: 'repository_attach' withArguments: {
					(#repository -> repositoryName).
					(#location -> location pathString).
					(#subdirectory -> 'interop/src') } asDictionary.
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			#( 'repository_head_adopt' 'repository_reload' ) do: [ :toolName |
					self write: toolName to: location / 'notes.txt'.
					self commitAllIn: location message: 'Move HEAD'.
					result := self callToolNamed: toolName withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: repository subdirectory equals: 'interop/src'.
					self assert: (self packageNamesIn: repository) equals: { 'MCPToolRepositoryOperationInterop' } ].

			(self classNamed: 'MCPToolRepositoryOperationInteropClass') compile: 'changed ^ true' classified: 'accessing'.
			result := self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
			self
				assertCollection: ((self dataFrom: result) at: #written)
				includesAll: #( 'interop/src/MCPToolRepositoryOperationInterop/MCPToolRepositoryOperationInteropClass.class.st' ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadClearsModifiedPackagesWhenReferenceAlreadyMatchesHead [

	| data repository result |
	repository := self newTestRepositoryNamed: 'MCP Adopt Clean Test Repository'.
	repository headCommitId: 'head-1'.
	repository headDescription: 'main'.
	repository modifiedPackageNames: #( 'MCP' ).
	repository workingCopy referenceCommit: (MCPTestRepositoryCommit id: 'head-1').
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_head_adopt' withArguments: {
					          (#repository -> repository name).
					          (#branch -> 'main') } asDictionary.
			data := self dataFrom: result.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assertEmpty: repository modifiedPackages.
			self
				assert: (self summaryFrom: result)
				equals:
				'Repository MCP Adopt Clean Test Repository already referred to HEAD head-1 on branch main, and no longer marks MCP as modified.'.
			self assert: (data at: #unmarkedPackages) equals: #( 'MCP' ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadClearsTheMarkWhereTheImageHoldsWhatHeadHolds [
	"Git commits the exported files outside the image; adopting that HEAD clears the mark, since the image holds what HEAD holds."

	| className location packageName repository repositoryName result |
	repositoryName := 'MCP Adopt Head Clears Test'.
	packageName := 'MCPToolRepositoryOperationAdoptClearsPackage'.
	className := 'MCPToolRepositoryOperationAdoptClearsClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAdoptClears'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitAllIn: location message: 'Write the package'.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: (repository modifiedPackages collect: [ :each | each name ] as: Array) equals: { packageName }.
					result := self callToolNamed: 'repository_head_adopt' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assertEmpty: repository modifiedPackages.
					self assert: ((self dataFrom: result) at: #unmarkedPackages) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadKeepsTheMarkOfAChangeHeadLacks [
	"A change the image holds and HEAD lacks stays marked after adopting, so Iceberg's commit and diff still see it."

	| className location packageName repository repositoryName result |
	repositoryName := 'MCP Adopt Head Keeps Test'.
	packageName := 'MCPToolRepositoryOperationAdoptKeepsPackage'.
	className := 'MCPToolRepositoryOperationAdoptKeepsClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAdoptKeeps'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitAllIn: location message: 'Write the package'.
					(self classNamed: className) compile: 'probe ^ 1' classified: 'probing'.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					result := self callToolNamed: 'repository_head_adopt' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (repository modifiedPackages collect: [ :each | each name ] as: Array) equals: { packageName }.
					self assert: ((self dataFrom: result) at: #modifiedPackages) equals: { packageName }.
					self assert: (repository workingCopy diffToReferenceCommit includesPackageNamed: packageName) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadKeepsThePackagesAddedAndRemovedSinceItsCommit [
	"Two packages are committed. One is then removed from the repository and another added to it, neither committed, while a commit made with git brings a fourth: the repository keeps both changes and takes the fourth."

	| location names packageDirectory repository repositoryName result |
	repositoryName := 'MCP Adopt Keeps Packages Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAdoptKeepsPackages'.
	names := #( 'MCPAdoptRemovedPackage' 'MCPAdoptKeptPackage' 'MCPAdoptAddedPackage' ).
	self withExportPackageNamed: names first className: 'MCPAdoptRemovedClass' do: [
			self withExportPackageNamed: names second className: 'MCPAdoptKeptClass' do: [
					self withExportPackageNamed: names third className: 'MCPAdoptAddedClass' do: [
							self withCleanRepositoryNamed: repositoryName location: location do: [
									self
										createRepositoryNamed: repositoryName
										location: location
										subdirectory: 'src'
										packages: (names first: 2).
									self commitRepositoryNamed: repositoryName message: 'Two packages'.
									self callToolNamed: 'repository_update' withArguments: {
											(#repository -> repositoryName).
											(#addPackages -> { names third }).
											(#removePackages -> { names first }) } asDictionary.
									packageDirectory := location / 'src' / 'MCPAdoptPulledPackage'.
									self write: 'Package { #name : ''MCPAdoptPulledPackage'' }' to: packageDirectory / 'package.st'.
									self commitAllIn: location message: 'A package from elsewhere'.

									result := self callToolNamed: 'repository_head_adopt' withArguments: { (#repository -> repositoryName) } asDictionary.
									self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
									repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
									self
										assertCollection: (self packageNamesIn: repository)
										hasSameElements: #( 'MCPAdoptKeptPackage' 'MCPAdoptAddedPackage' 'MCPAdoptPulledPackage' ) ] ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadNamesADetachedHead [

	| repository result |
	repository := self newTestRepositoryNamed: 'MCP Adopt Detached Head Test Repository'.
	repository headCommitId: '0123456789abcdef'.
	repository isDetachedHead: true.
	repository workingCopy referenceCommit: (MCPTestRepositoryCommit id: 'head-1').
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_head_adopt' withArguments: { (#repository -> repository name) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self
				assert: (self summaryFrom: result)
				equals: 'Repository MCP Adopt Detached Head Test Repository now refers to its detached HEAD 0123456.'.
			self assertEmpty: (self dataFrom: result) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadTakesTheCommitTheImageKnowsByItsIdAlone [
	"An image lists the projects it was built with at a commit known by its id alone. Given their checkout at that commit, the repository reads nothing from it until the image refers to the commit itself."

	| className location packageName repository repositoryName result |
	repositoryName := 'MCP Adopt Head Known By Id Test'.
	packageName := 'MCPToolRepositoryOperationAdoptKnownByIdPackage'.
	className := 'MCPToolRepositoryOperationAdoptKnownByIdClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAdoptKnownById'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self commitCheckoutNamed: repositoryName at: location holding: packageName.
					self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					repository workingCopy
						referenceCommit: (IceNoCommit repository: repository);
						referenceCommit: (IceUnknownCommit new
								 repository: repository;
								 id: repository headCommit id;
								 yourself).
					result := self callToolNamed: 'repository_head_adopt' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: ((self summaryFrom: result) includesSubstring: ' now refers to HEAD ').
					self deny: repository workingCopy referenceCommit isUnknownCommit.
					self assert: (self packageNamesIn: repository) equals: { packageName }.
					self assert: repository subdirectory equals: 'src'.
					self assertEmpty: repository modifiedPackages ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAdoptHeadValidatesExpectedBranch [

	| errorDetails repository result |
	repository := self newTestRepositoryNamed: 'MCP Adopt Head Branch Guard Test Repository'.
	repository branchName: 'main'.
	repository headCommitId: 'head-1'.
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_head_adopt' withArguments: {
					          (#repository -> repository name).
					          (#branch -> 'feature') } asDictionary.
			self assert: (self resultIndicatesError: result).
			self assert: ((self summaryFrom: result) includesSubstring: 'branch mismatch').
			errorDetails := self errorFrom: result.
			self assert: (errorDetails at: #action) equals: 'adoptHead'.
			self assert: (errorDetails at: #expectedBranch) equals: 'feature'.
			self assert: (errorDetails at: #actualBranch) equals: 'main'.
			self assert: repository actionLog asArray equals: #(  ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAnswersCountPackagesTooManyToName [
	"A checkout of Pharo registers hundreds."

	| names tool |
	tool := MCPToolAttachRepository new.
	names := (1 to: tool namedPackageLimit) collect: [ :each | 'Package-' , each printString ].
	self assert: ((tool dataForPackageNames: names) at: #packages) equals: names.
	self
		assert: (tool dataForPackageNames: (names copyWith: 'One-More'))
		equals: { (#packageCount -> (names size + 1)) } asDictionary.
	self assert: (tool textForPackageNames: #( 'A' 'B' )) equals: 'A, B'.
	self assert: (tool textForPackageNames: (names copyWith: 'One-More')) equals: (names size + 1) printString , ' packages'
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachGivesACheckoutWithoutProjectFileItsSubdirectory [

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Attach Without Project File Test'.
	packageName := 'MCPToolRepositoryOperationNoProjectPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachWithoutProjectFile'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationNoProjectClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#subdirectory -> 'src').
							(#packages -> { packageName }) } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					(location / '.project') ensureDelete.
					self commitAllIn: location message: 'Keep the sources without a project file'.
					self removeRegisteredRepositoriesNamed: repositoryName.
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString).
							          (#subdirectory -> 'src').
							          (#packages -> { packageName }) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: repository subdirectory equals: 'src'.
					self assert: (self packageNamesIn: repository) equals: { packageName }.
					self assert: ((self summaryFrom: result) includesSubstring: '.project').
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					self assert: ((location / '.project') contents includesSubstring: 'src') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachGivesAnEmptyCheckoutItsSubdirectory [

	| location repository repositoryName result |
	repositoryName := 'MCP Attach Unborn Subdirectory Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachUnbornSubdirectory'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			location ensureCreateDirectory.
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			result := self callToolNamed: 'repository_attach' withArguments: {
					          (#repository -> repositoryName).
					          (#location -> location pathString).
					          (#subdirectory -> 'src') } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self assert: repository subdirectory equals: 'src' ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachKeepsEveryPropertyOfAnUncommittedProjectFile [
	"The project read from a .project not committed yet holds all it says, so an export finds the file saying what the project says and leaves its bytes, and packages go where it says."

	| compact location packageName repositoryName result |
	repositoryName := 'MCP Attach Uncommitted Project Properties Test'.
	packageName := 'MCPToolRepositoryOperationUncommittedPropertiesPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachUncommittedProjectProperties'.
	compact := '{ ''srcDirectory'' : ''src'', ''tags'' : [ #system ] }' , String lf.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationUncommittedPropertiesClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
					self write: compact to: location / '.project'.
					result := self attachRepositoryNamed: repositoryName location: location pathString packages: { packageName }.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (location / '.project') contents equals: compact.
					self assert: (location / 'src' / packageName) isDirectory.
					self deny: (location / packageName) exists ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachKeepsEveryPropertyOfAnUncommittedPropertiesFile [
	"Beside an uncommitted .project, the .properties HEAD lacks is read from the checkout whole: a Tonel version it pins is what an export then writes."

	| location repository repositoryName result |
	repositoryName := 'MCP Attach Uncommitted Properties File Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachUncommittedPropertiesFile'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self write: 'A project' to: location / 'README.md'.
			self commitAllIn: location message: 'Add a README'.
			self write: '{ ''srcDirectory'' : ''src'' }' to: location / '.project'.
			self write: '{ #format : #tonel, #version : ''1.0'' }' to: location / 'src' / '.properties'.
			result := self callToolNamed: 'repository_attach' withArguments: {
					          (#repository -> repositoryName).
					          (#location -> location pathString) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self assert: repository properties writerClass id asString equals: 'tonel'.
			self assert: (repository properties properties at: #version) equals: '1.0' ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachMarksThePackagesItReadsUnderItsSubdirectory [
	"The packages a source directory given at attach holds replace those read at the root, so the marks are taken again: a package whose image differs from HEAD is marked."

	| location packageName repository repositoryName |
	repositoryName := 'MCP Attach Marks Subdirectory Packages Test'.
	packageName := 'MCPToolRepositoryOperationMarksPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachMarksSubdirectoryPackages'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationMarksClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					(location / '.project') ensureDelete.
					self write: '{ #format : #tonel }' to: location / 'src' / '.properties'.
					self commitAllIn: location message: 'Keep the sources without a project file'.
					self removeRegisteredRepositoriesNamed: repositoryName.
					(self class environment at: #MCPToolRepositoryOperationMarksClass) compile: 'probe ^ 1' classified: 'probing'.
					self callToolNamed: 'repository_attach' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#subdirectory -> 'src') } asDictionary.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: (repository modifiedPackages collect: [ :each | each name ] as: Array) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachPrefersItsSubdirectoryToAnUncommittedProjectFile [

	| location repository repositoryName result |
	repositoryName := 'MCP Attach Subdirectory Over Project File Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachSubdirectoryOverProjectFile'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self write: '{ ''srcDirectory'' : ''src'' }' to: location / '.project'.
			result := self callToolNamed: 'repository_attach' withArguments: {
					          (#repository -> repositoryName).
					          (#location -> location pathString).
					          (#subdirectory -> 'repository') } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self assert: repository subdirectory equals: 'repository'.
			self deny: ((self summaryFrom: result) includesSubstring: 'read from its .project') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachReadsACheckoutOlderThanProjectFilesAsFiletree [
	"A commit with FileTree packages and neither .project nor .properties is one older than both, which Iceberg reads as FileTree; a subdirectory given at attach keeps that reading."

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Attach Legacy Filetree Test'.
	packageName := 'MCPToolRepositoryOperationLegacyFiletreePackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachLegacyFiletree'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationLegacyFiletreeClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'repository'
						packages: { packageName }.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					repository workingCopy repositoryProperties fileFormatId: #filetree.
					self exportRepositoryNamed: repositoryName.
					(location / '.project') ensureDelete.
					(location / 'repository' / '.properties') ensureDelete.
					self commitAllIn: location message: 'Keep FileTree sources as before .project'.
					self removeRegisteredRepositoriesNamed: repositoryName.
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString).
							          (#subdirectory -> 'repository') } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: repository properties writerClass id asString equals: 'filetree'.
					self assert: (self packageNamesIn: repository) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachReadsAnUncommittedProjectFileAsTonelAfterACommit [
	"A checkout whose only commit holds a README, as a forge makes one, has no .project at HEAD and no .properties, which Iceberg reads as a commit older than .project, in FileTree. The project read from the checkout is not HEAD's, so it takes the format Iceberg gives a project it can read."

	| location repository repositoryName result |
	repositoryName := 'MCP Attach Uncommitted Project After Commit Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachUncommittedProjectAfterCommit'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self write: 'A project' to: location / 'README.md'.
			self commitAllIn: location message: 'Add a README'.
			self write: '{ ''srcDirectory'' : ''src'' }' to: location / '.project'.
			result := self callToolNamed: 'repository_attach' withArguments: {
					          (#repository -> repositoryName).
					          (#location -> location pathString) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self assert: repository subdirectory equals: 'src'.
			self assert: repository properties writerClass id asString equals: 'tonel' ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachReadsThePackagesOfACheckoutWithoutCommit [
	"A checkout with no commit has no HEAD to read its packages from, so attach reads those its source directory holds."

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Attach Packages Without Commit Test'.
	packageName := 'MCPToolRepositoryOperationWithoutCommitPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachPackagesWithoutCommit'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationWithoutCommitClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					(location / '.project') ensureDelete.
					self removeRegisteredRepositoriesNamed: repositoryName.
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString).
							          (#subdirectory -> 'src') } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: (self packageNamesIn: repository) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachReadsThePackagesOfACheckoutWithoutProjectFile [
	"A checkout with .project has the packages under its source directory registered at attach, so one without it, whose source directory says its format in .properties as Tonel checkouts did before .project, has them too once it is given that directory."

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Attach Reads Packages Without Project File Test'.
	packageName := 'MCPToolRepositoryOperationNoProjectReadPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachReadsWithoutProjectFile'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationNoProjectReadClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#subdirectory -> 'src').
							(#packages -> { packageName }) } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					(location / '.project') ensureDelete.
					location / 'src' / '.properties' writeStreamDo: [ :stream | stream nextPutAll: '{ #format : #tonel }' ].
					self commitAllIn: location message: 'Keep the sources without a project file'.
					self removeRegisteredRepositoriesNamed: repositoryName.
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString).
							          (#subdirectory -> 'src') } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: (self packageNamesIn: repository) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachReadsTheSourceDirectoryOfAnUncommittedProjectFile [
	"Iceberg reads the project from HEAD, so a checkout with no commit has none, whatever its .project says. Attach reads that file instead, finds the packages under the directory it names, and says where the directory came from."

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Attach Uncommitted Project File Test'.
	packageName := 'MCPToolRepositoryOperationUncommittedProjectPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachUncommittedProjectFile'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationUncommittedProjectClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self removeRegisteredRepositoriesNamed: repositoryName.
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: repository subdirectory equals: 'src'.
					self assert: (self packageNamesIn: repository) equals: { packageName }.
					self
						assert: (self summaryFrom: result)
						equals:
							('Attached repository {1} at {2}, which has no commit yet, with its sources in src, read from its .project, which is not committed yet.'
								 format: {
										 repositoryName.
										 location fullName }) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachRefusesADirectoryThatIsNoCheckout [

	| location repositoryName result |
	repositoryName := 'MCP Attach No Checkout Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachNoCheckout'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			location ensureCreateDirectory.
			result := self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryLocationNotGitRoot'.
			self
				assert: (self summaryFrom: result)
				equals:
					('Cannot attach repository {1}: {2} is not the root of a Git checkout. repository_create starts a repository there if it holds no file; otherwise run git init there first.'
						 format: {
								 repositoryName.
								 location fullName }).
			self deny: (self isRegistered: repositoryName) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachRefusesAMissingLocation [

	| location repositoryName result |
	repositoryName := 'MCP Attach Missing Location Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachMissingLocation'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			result := self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryLocationMissing'.
			self assert: (self summaryFrom: result) equals: ('Cannot attach repository {1}: {2} does not exist.' format: {
						 repositoryName.
						 location fullName }).
			self deny: (self isRegistered: repositoryName) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachRefusesARelativeLocation [

	| repositoryName result |
	repositoryName := 'MCP Attach Relative Location Test'.
	self removeRegisteredRepositoriesNamed: repositoryName.
	result := self attachRepositoryNamed: repositoryName location: 'zoo' packages: #(  ).
	self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryLocationNotAbsolute'.
	self
		assert: (self summaryFrom: result)
		equals:
			('Cannot attach repository {1}: location zoo is not an absolute path, and the image would resolve it against its own working directory, {2}. Give the full path.'
				 format: {
						 repositoryName.
						 FileSystem workingDirectory fullName }).
	self deny: (self isRegistered: repositoryName)
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachRefusesASecondSourceDirectoryOfARegisteredCheckout [

	| location otherName repositoryName result |
	repositoryName := 'MCP Attach Registered Source Directory Test'.
	otherName := 'MCP Attach Registered Source Directory Other'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachRegisteredSourceDirectory'.
	self withTwoSourceDirectoriesIn: location repositoryNamed: otherName do: [
			result := self callToolNamed: 'repository_attach' withArguments: {
					          (#repository -> repositoryName).
					          (#location -> location pathString).
					          (#subdirectory -> 'interop/src') } asDictionary.
			self
				assert: (self summaryFrom: result)
				equals:
					('Cannot attach repository {1}: repository {2} is already registered at {3}, and a repository has one source directory. For interop/src, attach another Git worktree, and leave the .project file that its export writes out of the commit.'
						 format: {
								 repositoryName.
								 otherName.
								 location pathString }).
			self deny: (self isRegistered: repositoryName) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachRegistersACheckoutAndSaysWhereItsHeadIs [
	"Attach registers a checkout as it is, and names its packages and its head, a branch or a detached commit. A package the checkout holds is no name mistyped, even when the image has yet to load it."

	| className headId location packageName repository repositoryName result |
	repositoryName := 'MCP Attach Test'.
	packageName := 'MCPToolRepositoryOperationAttachPackage'.
	className := 'MCPToolRepositoryOperationAttachClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttach'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self commitCheckoutNamed: repositoryName at: location holding: packageName.
					result := self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self
						assert: (self summaryFrom: result)
						equals: ('Attached repository {1} at {2}, on branch {3}, with its sources in src.' format: {
									 repositoryName.
									 location fullName.
									 (self git: 'symbolic-ref --short HEAD' in: location) }).
					self assert: ((self dataFrom: result) at: #packages) asArray equals: { packageName }.
					self assertEmpty: (self warningsFrom: result).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: repository location pathString equals: location pathString.
					self assert: repository subdirectory equals: 'src'.
					self assert: (self packageNamesIn: repository) equals: { packageName }.

					self removeRegisteredRepositoriesNamed: repositoryName.
					headId := self git: 'rev-parse HEAD' in: location.
					self git: 'checkout -q --detach' in: location.
					self removeClassNamed: className.
					self removePackageNamed: packageName.
					result := self attachRepositoryNamed: repositoryName location: location pathString packages: { packageName }.
					self
						assert: (self summaryFrom: result)
						equals: ('Attached repository {1} at {2}, on detached HEAD {3}, with its sources in src.' format: {
									 repositoryName.
									 location fullName.
									 (headId first: 7) }).
					self assertEmpty: (self warningsFrom: result) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachRegistersEveryPackageOfTheCheckoutWhateverItIsAsked [
	"Iceberg reads a package that a repository does not register as removed from it, and its commit deletes the files. So packages names what to add, never all that the repository is to manage, and its description says so."

	self assert: ((self inputPropertyNamed: 'packages' inTool: MCPToolAttachRepository new) description includesSubstring:
			 'besides those the checkout holds').
	self withCommittedCheckoutEndingLinesWith: String lf do: [ :repositoryName :location |
			| repository result |
			(IceRepository repositories detect: [ :each | each name asString = repositoryName ]) forget.
			result := self attachRepositoryNamed: repositoryName location: location pathString packages: #( 'MCPLineEnds-A' ).
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self
				assertCollection: (repository workingCopy packageNames collect: [ :each | each asString ])
				hasSameElements: #( 'MCPLineEnds-A' 'MCPLineEnds-B' ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachReportsDuplicateRepository [
	"The repository asked for is registered already, so it is the one to use."

	| location repository repositoryName result |
	repositoryName := 'MCP Attach Duplicate Test Repository'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachDuplicate'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			repository := self newRepositoryNamed: repositoryName location: location packageNames: #(  ).
			self withRegisteredRepository: repository do: [
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString) } asDictionary.
					self assert: (self resultIndicatesError: result).
					self
						assert: (self summaryFrom: result)
						equals:
							('Cannot attach repository {1}: repository {1} is already registered at {2}. Use it, or choose another location.' format: {
									 repositoryName.
									 location pathString }) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachTakesADotForTheRegisteredRootOfACheckout [
	"A .project whose srcDirectory is empty keeps the packages at the root of the checkout, which . and ./ name too."

	| location otherName repositoryName result |
	repositoryName := 'MCP Attach Root Source Directory Test'.
	otherName := 'MCP Attach Root Source Directory Other'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachRootSourceDirectory'.
	self withCleanRepositoryNamed: otherName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self write: '{ ''srcDirectory'' : '''' }' to: location / '.project'.
			self write: '{ #format : #tonel }' to: location / '.properties'.
			self commitAllIn: location message: 'Keep the packages at the root'.
			result := self attachRepositoryNamed: otherName location: location pathString packages: #(  ).
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			#( '.' './' ) do: [ :spelling |
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString).
							          (#subdirectory -> spelling) } asDictionary.
					self
						assert: (self summaryFrom: result)
						equals:
							('Cannot attach repository {1}: repository {2} is already registered at {3}. Use it, or choose another location.' format:
								 {
									 repositoryName.
									 otherName.
									 location pathString }) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachTakesAnotherSpellingOfTheRegisteredSourceDirectoryForIt [

	| location otherName repositoryName result |
	repositoryName := 'MCP Attach Spelled Source Directory Test'.
	otherName := 'MCP Attach Spelled Source Directory Other'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachSpelledSourceDirectory'.
	self withTwoSourceDirectoriesIn: location repositoryNamed: otherName do: [
			#( './src' 'src/' ) do: [ :spelling |
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString).
							          (#subdirectory -> spelling) } asDictionary.
					self
						assert: (self summaryFrom: result)
						equals:
							('Cannot attach repository {1}: repository {2} is already registered at {3}. Use it, or choose another location.' format:
								 {
									 repositoryName.
									 otherName.
									 location pathString }) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachTakesOverARegistrationWithoutCheckout [
	"A load from a remote registers its project with no location. Attaching a clone under that name takes that registration's place, and the repository it leaves lists its changes."

	| location packageName registered repositoryName result |
	repositoryName := 'MCP Attach Takes Over Test'.
	packageName := 'MCPToolRepositoryOperationTakeOverPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachTakesOver'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationTakeOverClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self commitCheckoutNamed: repositoryName at: location holding: packageName.
					IceLibgitRepository new
						name: repositoryName;
						register.
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert:
						((self summaryFrom: result) endsWith: ' It takes the place of the registration of that name, which had no location.').
					registered := IceRepository repositories select: [ :each | each name = repositoryName ].
					self assert: registered size equals: 1.
					self assert: registered anyOne mcpLocationString equals: location pathString.
					result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachTakesThePackagesOfTheSubdirectoryAsked [
	"The .project at HEAD names src, and the caller asks for the other source directory of the checkout."

	| location repository repositoryName result |
	repositoryName := 'MCP Attach Second Source Directory Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachSecondSourceDirectory'.
	self withTwoSourceDirectoriesIn: location repositoryNamed: repositoryName do: [
			self removeRegisteredRepositoriesNamed: repositoryName.
			result := self callToolNamed: 'repository_attach' withArguments: {
					          (#repository -> repositoryName).
					          (#location -> location pathString).
					          (#subdirectory -> 'interop/src') } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self assert: repository subdirectory equals: 'interop/src'.
			self assert: (self packageNamesIn: repository) equals: { 'MCPToolRepositoryOperationInterop' }.
			self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
			self deny: (location / 'interop' / 'src' / 'MCPToolRepositoryOperationCore') exists ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachWarnsOfAPackageInNeitherTheImageNorTheCheckout [
	"A package asked for that neither the image nor the checkout holds is likely a name mistyped."

	| location packageName repositoryName result |
	repositoryName := 'MCP Attach Package Nowhere Test'.
	packageName := 'MCPToolRepositoryOperationNowherePackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachPackageNowhere'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			result := self attachRepositoryNamed: repositoryName location: location pathString packages: { packageName }.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assert: (self warningsFrom: result) size equals: 1.
			self assert: ((self warningsFrom: result) first beginsWith: packageName , ' is in neither the image nor the checkout.') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachWarnsOfAnUncommittedProjectFileItCannotRead [
	"A .project that does not parse names no source directory, so attach keeps the sources at the root, as Iceberg would, and says why."

	| location repository repositoryName result |
	repositoryName := 'MCP Attach Unreadable Project File Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachUnreadableProjectFile'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self write: '{ ''srcDirectory'' : ' to: location / '.project'.
			result := self callToolNamed: 'repository_attach' withArguments: {
					          (#repository -> repositoryName).
					          (#location -> location pathString) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self assert: repository project isUnborn.
			self assert: ((self warningsFrom: result) includes:
					 ('Repository {1} has a .project that does not parse, so its sources are taken to be at its root. Fix the file and attach again, or give subdirectory.'
						  format: { repositoryName })) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachWithoutPackagesWarns [

	| location repositoryName result |
	repositoryName := 'MCP Attach Without Packages Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachWithoutPackages'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			result := self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			self
				assert: (self summaryFrom: result)
				equals: ('Attached repository {1} at {2}, which has no commit yet, with its sources at its root.' format: {
							 repositoryName.
							 location fullName }).
			self
				assert: (self warningsFrom: result) asArray
				equals: { ('Repository {1} has no packages; repository_update addPackages adds them.' format: { repositoryName }) }.
			self deny: ((self dataFrom: result) includesKey: #packages) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testAttachedCheckoutAtTheLoadedVersionStaysOnItsBranch [
	"A load naming the version an attached checkout's branch is at leaves the checkout as it is: on its branch, with its uncommitted changes. There is nothing to warn of."

	| branch location notes packageName repository repositoryName |
	repositoryName := 'MCP Attach Load Test'.
	packageName := 'MCPToolRepositoryOperationAttachLoadPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestAttachLoad'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationAttachLoadClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self commitCheckoutNamed: repositoryName at: location holding: packageName.
					notes := location / 'notes.txt'.
					self write: 'committed' to: notes.
					self commitAllIn: location message: 'Add notes'.
					self git: 'tag v1' in: location.
					self write: 'uncommitted' to: notes.
					branch := self git: 'symbolic-ref --short HEAD' in: location.
					self deny:
						(self resultIndicatesError: (self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ))).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].

					[ (repository metacelloAdapter: 'v1') loadPackageNamed: packageName intoLoader: MCVersionLoader new ]
						on: MCPCheckoutLeftInPlace
						do: [ :warning | self fail: warning messageText ].
					self assert: notes contents equals: 'uncommitted'.
					self assert: (self git: 'symbolic-ref --short HEAD' in: location) equals: branch ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testChangeListComparesAPackageWhoseFilesWereEdited [
	"The image holds what the last commit does, so Iceberg marks nothing, while the files hold an edit that nobody committed."

	self withCommittedCheckoutEndingLinesWith: String lf do: [ :repositoryName :location |
			| committed file |
			file := location / 'src' / 'MCPLineEnds-A' / 'MCPLineEndsAlpha.class.st'.
			committed := file contents.
			self write: (committed copyReplaceAll: '^ 1' with: '^ 100') to: file.
			self assert: (self changeListNamesUnder: #imageModifiedPackages of: repositoryName) equals: #( 'MCPLineEnds-A' ).
			self write: committed , String lf to: file.
			self assertEmpty: (self changeListNamesUnder: #imageModifiedPackages of: repositoryName).
			self assert: (self changeListPathsOf: repositoryName) equals: #( 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st' ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testChangeListNamesThePathsGitNames [

	self withCommittedCheckoutEndingLinesWith: String lf do: [ :repositoryName :location |
			self assertEmpty: (self changeListPathsOf: repositoryName).
			self write: 'notes' to: location / 'l''été notes.txt'.
			self write: 'more' to: location / 'src' / 'more.txt'.
			(location / '.project') ensureDelete.
			self assert: (self uncommittedPathsIn: location) size equals: 3.
			self assert: (self changeListPathsOf: repositoryName) equals: (self uncommittedPathsIn: location) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testChangeListSaysWhenNothingIsUncommitted [

	| location packageName repositoryName result |
	repositoryName := 'MCP Change List Nothing Uncommitted Test'.
	packageName := 'MCPToolRepositoryOperationNothingUncommittedPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestChangeListNothingUncommitted'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationNothingUncommittedClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitRepositoryNamed: repositoryName message: 'Hold the package'.
					result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self
						assert: (self summaryFrom: result)
						equals:
						('Repository {1} has no uncommitted changes: the image matches its files and git sees none.' format: { repositoryName }).
					self assertEmpty: (self dataFrom: result) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCheckoutBranchLoadsTargetBranchSnapshot [

	| baseBranch checkoutResult className extraSelector featureBranch location packageName repository repositoryName |
	repositoryName := 'MCP Repository Command Checkout Branch Test'.
	packageName := 'MCPToolRepositoryOperationCheckoutPackage'.
	className := 'MCPToolRepositoryOperationCheckoutClass'.
	extraSelector := #staleBranchOnlyValue.
	featureBranch := 'feature-with-stale-method'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCheckoutBranch'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					self commitAllIn: location message: 'Prepare checkout base branch'.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					baseBranch := repository branchName.
					self shellCommand: (String streamContents: [ :stream |
							 stream << 'git -C ' << (self shellQuote: location pathString) << ' checkout -b ' << (self shellQuote: featureBranch) ]).
					(self classNamed: className) compile: 'staleBranchOnlyValue ^ 42' classified: 'tests'.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					self commitAllIn: location message: 'Add branch-only method'.
					self removeRegisteredRepositoriesNamed: repositoryName.
					self callToolNamed: 'repository_attach' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					self assert: ((self classNamed: className) includesSelector: extraSelector).
					self shellCommand: (String streamContents: [ :stream |
							 stream << 'git -C ' << (self shellQuote: location pathString) << ' checkout ' << (self shellQuote: baseBranch) ]).
					checkoutResult := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: checkoutResult) description: (self summaryFrom: checkoutResult).
					self deny: ((self classNamed: className) includesSelector: extraSelector) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testClassCreateSaysNothingOfANewPackageARepositoryRegisters [
	"A repository may register a package the image lacks, as one its checkout holds that no load brought in. A class_create that makes that package makes one export writes, so it says nothing of a package in no repository."

	| className location newPackageName packageName repositoryName result |
	repositoryName := 'MCP Registered New Package Test'.
	packageName := 'MCPToolRepositoryOperationRegisteredNewPackageBase'.
	newPackageName := 'MCPToolRepositoryOperationRegisteredNewPackage'.
	className := 'MCPToolRepositoryOperationRegisteredNewPackageClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestRegisteredNewPackage'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationRegisteredNewPackageBaseClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					[
						self
							createRepositoryNamed: repositoryName
							location: location
							subdirectory: 'src'
							packages: { packageName }.
						self callToolNamed: 'repository_update' withArguments: {
								(#repository -> repositoryName).
								(#addPackages -> { newPackageName }) } asDictionary.
						self deny: (self packageOrganizer hasPackage: newPackageName).
						result := self callToolNamed: 'class_create' withArguments: {
								          (#name -> className).
								          (#superclass -> 'Object').
								          (#package -> newPackageName) } asDictionary.
						self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
						self assert: (self packageOrganizer hasPackage: newPackageName).
						self assertEmpty: (self warningsFrom: result) ] ensure: [
							self removeClassNamed: className.
							self removePackageNamed: newPackageName ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitCreatesCommitAndReturnsResult [

	| data location otherFiles packageName repositoryName result |
	repositoryName := 'MCP Repository Command Commit Test'.
	packageName := 'MCPToolRepositoryOperationCommitPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCommit'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationCommitClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: nil
						packages: { packageName }.
					result := self commitRepositoryNamed: repositoryName message: 'Initial commit MCP test'.
					data := self dataFrom: result.
					self
						assert: (self summaryFrom: result)
						equals: ('Committed repository {1} on branch {2}: {3} Initial commit MCP test' format: {
									 repositoryName.
									 (self git: 'symbolic-ref --short HEAD' in: location).
									 ((self git: 'rev-parse HEAD' in: location) first: 7) }).
					self assertCollection: data keys hasSameElements: #( packages otherFiles ).
					self assert: (data at: #packages) asArray equals: { packageName }.
					otherFiles := OrderedCollection with: '.project'.
					(location / '.properties') exists ifTrue: [ otherFiles add: '.properties' ].
					self assert: (data at: #otherFiles) asArray equals: otherFiles asArray sort ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitKeepsAMessageAsItIsWritten [

	| message result |
	message := String streamContents: [ :stream |
		           stream << 'L''été "quoted" at 100% & <more>' << String lf << String lf << 'Second %PATH% paragraph.' ].
	self withCommittedCheckoutEndingLinesWith: String lf do: [ :repositoryName :location |
			self write: 'notes' to: location / 'l''été notes.txt'.
			result := self commitRepositoryNamed: repositoryName message: message.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assertEmpty: (self uncommittedPathsIn: location).
			self assert: (self git: 'log -1 --format=%B' in: location) equals: message ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitMessageLeavesWithLineFeeds [
	"A message arrives as the image keeps text, with carriage returns. Git, outside the image, takes line feeds, or keeps the whole message on one line."

	| location packageName repositoryName result |
	repositoryName := 'MCP Repository Command Commit Line Endings Test'.
	packageName := 'MCPToolRepositoryOperationCommitLineEndingsPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCommitLineEndings'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationCommitLineEndingsClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: nil
						packages: { packageName }.
					result := self
						          commitRepositoryNamed: repositoryName
						          message: (String streamContents: [ :stream | stream << 'Subject' << String cr << String cr << 'Body' ]).
					self assert: ((self summaryFrom: result) endsWith: ' Subject').
					self
						assert: (self git: 'log -1 --format=%B' in: location)
						equals: (String streamContents: [ :stream | stream << 'Subject' << String lf << String lf << 'Body' ]) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitNamesOnlyRegisteredPackages [
	"With the sources at the root, a directory written by hand is a path, not a package."

	| data location packageName repositoryName result |
	repositoryName := 'MCP Commit Registered Packages Test'.
	packageName := 'MCPToolRepositoryOperationCommitRegisteredPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCommitRegisteredPackages'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationCommitRegisteredClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: nil
						packages: { packageName }.
					self write: '# Zoo' to: location / 'README.md'.
					self write: 'x' to: location / 'Other' / 'x.st'.
					result := self commitRepositoryNamed: repositoryName message: 'Write the package beside other files'.
					data := self dataFrom: result.
					self assert: (data at: #packages) asArray equals: { packageName }.
					self assertCollection: (data at: #otherFiles) includesAll: #( 'README.md' 'Other/x.st' ).
					self deny: ((data at: #otherFiles) anySatisfy: [ :each | each beginsWith: packageName ]) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitOfARepositoryWithoutPackages [
	"With no package to write, a commit takes what git sees in the checkout, and says so."

	| data location repositoryName result |
	repositoryName := 'MCP Commit Without Packages Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCommitWithoutPackages'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			location ensureCreateDirectory.
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self callToolNamed: 'repository_attach' withArguments: {
					(#repository -> repositoryName).
					(#location -> location pathString) } asDictionary.
			self write: 'a' to: location / 'a.txt'.
			result := self commitRepositoryNamed: repositoryName message: 'Add a file written by hand'.
			data := self dataFrom: result.
			self
				assert: (self warningsFrom: result) asArray
				equals:
				{ ('Repository {1} has no packages, so this commit holds only what git saw in its checkout.' format: { repositoryName }) }.
			self assert: (data at: #otherFiles) asArray equals: #( 'a.txt' ).
			self deny: (data includesKey: #packages).
			self assert: (self git: 'log -1 --format=%s' in: location) equals: 'Add a file written by hand' ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitRefusesWhenGitMovedHeadOutsideTheImage [
	"Committing writes the image's packages over HEAD's files; after a commit made outside the image, that would undo it, so commit refuses, as Iceberg does, and writes nothing."

	| className location packageName repositoryName result |
	repositoryName := 'MCP Commit Behind Head Test'.
	packageName := 'MCPToolRepositoryOperationCommitBehindPackage'.
	className := 'MCPToolRepositoryOperationCommitBehindClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCommitBehind'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self commitProbeOutsideTheImageTo: location / 'src' / packageName / (className , '.class.st').
					(self classNamed: className) compile: 'other ^ 2' classified: 'probing'.
					result := self commitRepositoryNamed: repositoryName message: 'Undo the probe'.
					self assert: (self resultIndicatesError: result).
					self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryReferenceBehindHead'.
					self assertEmpty: (self git: 'status --porcelain' in: location).
					self assert: ((location / 'src' / packageName / (className , '.class.st')) contents includesSubstring: 'probe') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitRefusesWhenThereIsNothingToCommit [

	| location packageName repositoryName result |
	repositoryName := 'MCP Repository Command Refused Commit Test'.
	packageName := 'MCPToolRepositoryOperationRefusedCommitPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestRefusedCommit'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationRefusedCommitClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: nil
						packages: { packageName }.
					self commitRepositoryNamed: repositoryName message: 'Initial commit from MCP test'.
					result := self commitRepositoryNamed: repositoryName message: 'Second commit from MCP test'.
					self assert: (self resultIndicatesError: result).
					self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryNothingToCommit'.
					self
						assert: (self summaryFrom: result)
						equals:
							('Repository {1} has nothing to commit: the image matches its files and git sees no change in its checkout.' format:
								 { repositoryName }) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitUsesFallbackGitIdentityWhenGitSignatureIsUnavailable [

	| location message packageName repositoryName result |
	repositoryName := 'MCP Repository Command Commit Fallback Identity Test'.
	packageName := 'MCPToolRepositoryOperationCommitFallbackIdentityPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCommitFallbackIdentity'.
	message := 'Commit with fallback identity from MCP test'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationCommitFallbackIdentityClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: nil
						packages: { packageName }.
					self shellCommand: (String streamContents: [ :stream |
							 stream << 'git -C ' << (self shellQuote: location pathString) << ' config user.name ' << (self shellQuote: '') ]).
					self shellCommand: (String streamContents: [ :stream |
							 stream << 'git -C ' << (self shellQuote: location pathString) << ' config user.email ' << (self shellQuote: '') ]).
					result := self commitRepositoryNamed: repositoryName message: message.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: ((self summaryFrom: result) endsWith: ' ' , message).
					self assert: (self git: 'log -1 --format=%an' in: location) equals: 'MCP' ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitWarnsOfARegisteredPackageNotInTheImage [

	| absentPackageName location packageName repositoryName result |
	repositoryName := 'MCP Commit Warns Absent Package Test'.
	packageName := 'MCPToolRepositoryOperationCommitWarnsPackage'.
	absentPackageName := 'MCPToolRepositoryOperationCommitWarnsAbsentPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCommitWarnsAbsentPackage'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationCommitWarnsClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self callToolNamed: 'repository_update' withArguments: {
							(#repository -> repositoryName).
							(#addPackages -> { absentPackageName }) } asDictionary.
					result := self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self
						assert: (self warningsFrom: result) asArray
						equals:
							{ ('{1} is registered in repository {2} but not in the image, so export did not write it; its files in the checkout are left as they are. If it no longer belongs to the repository, repository_update removePackages drops it.'
								 format: {
										 absentPackageName.
										 repositoryName }) } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCommitWritesTheProjectFileAnAttachGave [

	| location packageName repositoryName result |
	repositoryName := 'MCP Commit Pending Project File Test'.
	packageName := 'MCPToolRepositoryOperationPendingProjectPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCommitPendingProjectFile'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationPendingProjectClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#subdirectory -> 'src').
							(#packages -> { packageName }) } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					(location / '.project') ensureDelete.
					self commitAllIn: location message: 'Keep the sources without a project file'.
					self removeRegisteredRepositoriesNamed: repositoryName.
					self callToolNamed: 'repository_attach' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#subdirectory -> 'src').
							(#packages -> { packageName }) } asDictionary.
					result := self callToolNamed: 'repository_commit' withArguments: {
							          (#repository -> repositoryName).
							          (#message -> 'Name the source directory') } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: ((location / '.project') contents includesSubstring: 'src') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateCountsAGitDirectoryThatIsNoRootAsAFile [
	"A .git that makes no Git root is something there create would write over, so it is named as a file."

	| location repositoryName result |
	repositoryName := 'MCP Create Broken Git Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateBrokenGit'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			(location / '.git') ensureCreateDirectory.
			result := self refusedCreateNamed: repositoryName location: location pathString.
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryLocationNotEmpty'.
			self assert: ((self summaryFrom: result) includesSubstring: ' already holds a file, .git. Give ').
			self deny: (self isRegistered: repositoryName) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateCreatesAndRegistersRepository [

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Repository Command Create Test'.
	packageName := 'MCPToolRepositoryOperationCreatePackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreate'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationCreateClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					result := self
						          createRepositoryNamed: repositoryName
						          location: location
						          subdirectory: 'src'
						          packages: { packageName }.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self
						assert: (self summaryFrom: result)
						equals: ('Created repository {1} at {2}, with its sources in src; repository_export writes its packages there.' format: {
									 repositoryName.
									 location fullName }).
					self assert: ((self dataFrom: result) at: #packages) asArray equals: { packageName }.
					self assert: repository location pathString equals: location pathString.
					self assert: repository subdirectory equals: 'src'.
					self assert: (self packageNamesIn: repository) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateNamesTheFirstFilesADirectoryHolds [
	"The files a refusal names are found level by level in name order, and three are as many as it names."

	| location repositoryName |
	repositoryName := 'MCP Create First Files Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateFirstFiles'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self write: 'c' to: location / 'b' / 'c.txt'.
			self write: 'a' to: location / 'a.txt'.
			self write: 'finder' to: location / '.DS_Store'.
			self assert: ((self summaryFrom: (self refusedCreateNamed: repositoryName location: location pathString)) includesSubstring:
					 ' already holds files, such as a.txt and b/c.txt. Give ').
			self write: 'e' to: location / 'e.txt'.
			self write: 'd' to: location / 'd.txt'.
			self assert: ((self summaryFrom: (self refusedCreateNamed: repositoryName location: location pathString)) includesSubstring:
					 ' already holds files, such as a.txt, b/c.txt and d.txt. Give ') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateRefusesACheckoutWithCommits [

	| headBefore location repositoryName result |
	repositoryName := 'MCP Create Checkout With Commits Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateCheckoutWithCommits'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self write: 'zoo' to: location / 'README.md'.
			self commitAllIn: location message: 'Start the zoo'.
			headBefore := self git: 'log --format=%H' in: location.
			result := self refusedCreateNamed: repositoryName location: location pathString.
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryLocationIsCheckout'.
			self
				assert: (self summaryFrom: result)
				equals: ('Cannot create repository {1}: {2} is already a Git checkout. Register it with repository_attach instead.' format: {
							 repositoryName.
							 location fullName }).
			self deny: (self isRegistered: repositoryName).
			self assert: (self git: 'log --format=%H' in: location) equals: headBefore ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateRefusesADirectoryHoldingFiles [

	| location repositoryName result |
	repositoryName := 'MCP Create Directory Holding Files Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateDirectoryHoldingFiles'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self write: 'a' to: location / 'a.txt'.
			result := self refusedCreateNamed: repositoryName location: location pathString.
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryLocationNotEmpty'.
			self
				assert: (self summaryFrom: result)
				equals:
					('Cannot create repository {1}: {2} already holds a file, a.txt. Give a location that does not exist yet or holds no file; to keep what is there, run git init there and register it with repository_attach.'
						 format: {
								 repositoryName.
								 location fullName }).
			self deny: (location / '.git') exists.
			self deny: (self isRegistered: repositoryName) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateRefusesAFile [

	| location repositoryName result |
	repositoryName := 'MCP Create File Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateFile'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self write: 'a file' to: location.
			[
				result := self refusedCreateNamed: repositoryName location: location pathString.
				self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryLocationNotDirectory'.
				self
					assert: (self summaryFrom: result)
					equals: ('Cannot create repository {1}: {2} is a file. Give a directory that does not exist yet or holds no file.' format: {
								 repositoryName.
								 location fullName }).
				self assert: location contents equals: 'a file' ] ensure: [ location ensureDelete ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateRefusesAPackageNotInTheImage [
	"A registration naming a package the image lacks would only be one to repair; the refusal names the package meant."

	| location packageName repositoryName result summary typo |
	repositoryName := 'MCP Create Missing Package Test'.
	packageName := 'MCPToolRepositoryOperationTypoPackage'.
	typo := packageName allButLast , 's'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateMissingPackage'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationTypoClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					result := self callToolNamed: 'repository_create' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString).
							          (#packages -> {
								           packageName.
								           typo }) } asDictionary.
					self assert: (self resultIndicatesError: result).
					self assert: ((self errorFrom: result) at: #errorCode) equals: 'PackageNotFound'.
					summary := self summaryFrom: result.
					self assert: (summary beginsWith: ('Cannot create repository {1}: package {2} does not exist.' format: {
									  repositoryName.
									  typo })).
					self assert: (summary includesSubstring: ' Did you mean: ').
					self assert: (summary includesSubstring: packageName).
					self assert:
						(summary endsWith: ' Create the package first, or leave it out and add it later with repository_update addPackages.').
					self deny: location exists.
					self deny: (self isRegistered: repositoryName) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateRefusesARegisteredLocation [

	| location otherName registered repositoryName result |
	repositoryName := 'MCP Create Registered Location Test'.
	otherName := 'MCP Create Registered Location Other'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateRegisteredLocation'.
	self deleteDirectoryIfExists: location.
	registered := self newRepositoryNamed: otherName location: location packageNames: #(  ).
	self withRegisteredRepository: registered do: [
			result := self refusedCreateNamed: repositoryName location: location pathString.
			self
				assert: (self summaryFrom: result)
				equals:
					('Cannot create repository {1}: repository {2} is already registered at {3}. Use it, or choose another location.' format: {
							 repositoryName.
							 otherName.
							 location pathString }).
			self deny: (self isRegistered: repositoryName).
			self deny: location exists ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateRefusesARegisteredName [

	| location registered registeredLocation repositoryName result |
	repositoryName := 'MCP Create Registered Name Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateRegisteredName'.
	registeredLocation := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateRegisteredNameElsewhere'.
	registered := self newRepositoryNamed: repositoryName location: registeredLocation packageNames: #(  ).
	self deleteDirectoryIfExists: location.
	self withRegisteredRepository: registered do: [
			result := self refusedCreateNamed: repositoryName location: location pathString.
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryAlreadyRegistered'.
			self
				assert: (self summaryFrom: result)
				equals:
					('Cannot create repository {1}: a repository of that name is already registered, at {2}. Choose another name.' format: {
							 repositoryName.
							 registeredLocation pathString }).
			self assert: ((self errorFrom: result) at: #matchingRepositories) asArray equals: { repositoryName }.
			self deny: location exists ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateRefusesARegisteredNameWithNoLocation [

	| location registered registry repositoryName result |
	repositoryName := 'MCP Create Registered Without Location Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateRegisteredWithoutLocation'.
	self deleteDirectoryIfExists: location.
	registered := IceLibgitRepository new
		              name: repositoryName;
		              yourself.
	registry := IceRepository registry.
	registry add: registered.
	[
		result := self refusedCreateNamed: repositoryName location: location pathString.
		self
			assert: (self summaryFrom: result)
			equals:
				('Cannot create repository {1}: a repository of that name is already registered, with no location. Choose another name.'
					 format: { repositoryName }).
		self deny: location exists ] ensure: [ registry remove: registered ifAbsent: [ ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateRefusesARelativeLocation [
	"The image resolves a relative path against its own working directory, which is not the caller's."

	| relative repositoryName result |
	repositoryName := 'MCP Create Relative Location Test'.
	relative := 'mcp-create-relative'.
	self withCleanRepositoryNamed: repositoryName location: FileSystem workingDirectory / relative do: [
			result := self refusedCreateNamed: repositoryName location: relative.
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryLocationNotAbsolute'.
			self
				assert: (self summaryFrom: result)
				equals:
					('Cannot create repository {1}: location mcp-create-relative is not an absolute path, and the image would resolve it against its own working directory, {2}. Give the full path.'
						 format: {
								 repositoryName.
								 FileSystem workingDirectory fullName }).
			self deny: (FileSystem workingDirectory / relative) exists.
			self deny: (self isRegistered: repositoryName) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateTakesADirectoryHoldingOnlyDsStore [
	"macOS's Finder leaves .DS_Store files behind; they are not files create could lose, and it leaves them where they are."

	| location repositoryName |
	repositoryName := 'MCP Create DS Store Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateDsStore'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self write: 'finder' to: location / '.DS_Store'.
			self write: 'finder' to: location / 'src' / '.DS_Store'.
			self
				createRepositoryNamed: repositoryName
				location: location
				subdirectory: 'src'
				packages: #(  ).
			self assert: (self isRegistered: repositoryName).
			self assert: (location / '.DS_Store') exists.
			self assert: (location / 'src' / '.DS_Store') exists ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateTakesADirectoryHoldingOnlyEmptyDirectories [
	"An agent that makes the source directory first has made nothing create could lose."

	| location repositoryName result |
	repositoryName := 'MCP Create Empty Subdirectories Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateEmptySubdirectories'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			(location / 'src') ensureCreateDirectory.
			result := self
				          createRepositoryNamed: repositoryName
				          location: location
				          subdirectory: nil
				          packages: #(  ).
			self
				assert: (self summaryFrom: result)
				equals:
					('Created repository {1} at {2}, with its sources at its root; repository_export writes its packages there.' format: {
							 repositoryName.
							 location fullName }).
			self assert: (self isRegistered: repositoryName).
			self assert: (location / 'src') isDirectory ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateTakesAnEmptyDirectory [

	| location packageName repositoryName result |
	repositoryName := 'MCP Create Empty Directory Test'.
	packageName := 'MCPToolRepositoryOperationEmptyDirectoryPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateEmptyDirectory'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationEmptyDirectoryClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					location ensureCreateDirectory.
					result := self
						          createRepositoryNamed: repositoryName
						          location: location
						          subdirectory: 'src'
						          packages: { packageName }.
					self
						assert: (self summaryFrom: result)
						equals: ('Created repository {1} at {2}, with its sources in src; repository_export writes its packages there.' format: {
									 repositoryName.
									 location fullName }).
					self assert: (location / '.git') exists.
					self assert: (location / 'src') isDirectory.
					self assert: ((self dataFrom: result) at: #packages) asArray equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateTakesAnEmptyGitRepositoryAndKeepsItsConfiguration [
	"git init, perhaps with a remote set, is what an agent runs before create; create registers that repository and touches nothing in .git."

	| location packageName repositoryName result |
	repositoryName := 'MCP Create Empty Git Repository Test'.
	packageName := 'MCPToolRepositoryOperationEmptyGitPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateEmptyGit'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationEmptyGitClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
					self git: 'remote add origin https://example.com/x.git' in: location.
					result := self
						          createRepositoryNamed: repositoryName
						          location: location
						          subdirectory: 'src'
						          packages: { packageName }.
					self
						assert: (self summaryFrom: result)
						equals:
							('Created repository {1} in the empty Git repository at {2}, with its sources in src; repository_export writes its packages there.'
								 format: {
										 repositoryName.
										 location fullName }).
					self assert: ((self dataFrom: result) at: #packages) asArray equals: { packageName }.
					self assert: (self git: 'remote get-url origin' in: location) equals: 'https://example.com/x.git'.
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: ((STON fromString: (location / '.project') contents) at: 'srcDirectory') equals: 'src'.
					self assert: (location / 'src' / packageName) isDirectory ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateWarnsOfAPackageRegisteredElsewhere [
	"Two registrations claiming one package is a hazard, so the second says so."

	| firstLocation firstName location packageName repositoryName result |
	firstName := 'MCP Create Shared Package First Test'.
	repositoryName := 'MCP Create Shared Package Test'.
	packageName := 'MCPToolRepositoryOperationSharedPackage'.
	firstLocation := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateSharedPackageFirst'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateSharedPackage'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationSharedClass' do: [
			self withCleanRepositoryNamed: firstName location: firstLocation do: [
					self withCleanRepositoryNamed: repositoryName location: location do: [
							result := self
								          createRepositoryNamed: firstName
								          location: firstLocation
								          subdirectory: nil
								          packages: { packageName }.
							self assertEmpty: (self warningsFrom: result).
							result := self
								          createRepositoryNamed: repositoryName
								          location: location
								          subdirectory: nil
								          packages: { packageName }.
							self assert: (self warningsFrom: result) asArray equals: { ('{1} is also registered in repository {2}.' format: {
										 packageName.
										 firstName }) } ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testCreateWithoutPackagesWarns [

	| location repositoryName result |
	repositoryName := 'MCP Create Without Packages Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestCreateWithoutPackages'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			result := self
				          createRepositoryNamed: repositoryName
				          location: location
				          subdirectory: nil
				          packages: #(  ).
			self
				assert: (self warningsFrom: result) asArray
				equals: { ('Repository {1} has no packages yet; repository_update addPackages adds them.' format: { repositoryName }) }.
			self deny: ((self dataFrom: result) includesKey: #packages) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiffCanReportImageModifiedPackagesWithoutWorkingCopyDiff [

	| data repository result |
	repository := self newTestRepositoryNamed: 'MCP Diff Package Only Test Repository'.
	repository modifiedPackageNames: #( 'MCP-Test-Dirty' ).
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repository name) } asDictionary.
			data := self dataFrom: result.
			self deny: (result at: #isError ifAbsent: false).
			self assert: (self summaryFrom: result) equals: 'Repository MCP Diff Package Only Test Repository has uncommitted changes.'.
			self assertCollection: data keys hasSameElements: #( imageModifiedPackages ).
			self assert: (data at: #imageModifiedPackages) equals: #( 'MCP-Test-Dirty' ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiffComparesEveryPackageWhenGitMovedHeadOutsideTheImage [
	"A commit made outside the image leaves it referring to the commit before, against which nothing is marked; the change list still finds the package whose files differ, and names what the image lacks."

	| data location packageName repositoryName result |
	repositoryName := 'MCP Diff Behind Head Test'.
	packageName := 'MCPToolRepositoryOperationDiffBehindPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestDiffBehind'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationDiffBehindClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self commitProbeOutsideTheImageTo: location / 'src' / packageName / 'MCPToolRepositoryOperationDiffBehindClass.class.st'.
					result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary.
					data := self dataFrom: result.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (data at: #imageModifiedPackages) equals: { packageName }.
					self assert: (self warningsFrom: result) size equals: 1.
					self assert:
						((self warningsFrom: result) first includesSubstring:
							 'MCPToolRepositoryOperationDiffBehindClass>>probe, which the image lacks') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiffLeavesOutAPackageMarkedOverNothing [
	"Iceberg marks a package on any change, so a method compiled and removed again leaves a mark over nothing until the marks are next computed against a commit. The change list answers what differs from the files, not the mark."

	| class className data location packageName repository repositoryName result |
	repositoryName := 'MCP Repository Command Diff Mark Test'.
	packageName := 'MCPToolRepositoryOperationDiffMarkPackage'.
	className := 'MCPToolRepositoryOperationDiffMarkClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestDiffMark'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					class := self classNamed: className.
					class compile: 'probe ^ 1' classified: 'probing'.
					class removeSelector: #probe.
					self assert: (repository modifiedPackages collect: [ :each | each name ] as: Array) equals: { packageName }.
					result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary.
					data := self dataFrom: result.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self deny: (data includesKey: #imageModifiedPackages) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiffListsAPackageWhoseImageDiffersFromItsFiles [

	| className data location packageName repositoryName result |
	repositoryName := 'MCP Repository Command Diff Differs Test'.
	packageName := 'MCPToolRepositoryOperationDiffDiffersPackage'.
	className := 'MCPToolRepositoryOperationDiffDiffersClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestDiffDiffers'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					(self classNamed: className) compile: 'probe ^ 1' classified: 'probing'.
					result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary.
					data := self dataFrom: result.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (data at: #imageModifiedPackages) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiffReadsItsRequest [

	| request tool |
	tool := MCPToolListRepositoryChanges new.
	request := tool requestFromToolCallArguments: { (#repository -> 'MCP') } asDictionary.

	self assert: (tool mutationActionFor: request checked: true) equals: 'diff'
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiffReportsImageChangesWithoutWriting [
	"A package loaded in the image and never written is what git cannot see, and what the change list exists to report."

	| childNames data location packageName repository repositoryName result |
	repositoryName := 'MCP Repository Command Diff Test'.
	packageName := 'MCPToolRepositoryOperationDiffPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestDiff'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationDiffClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assertEmpty: repository index.
					result := self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary.
					data := self dataFrom: result.
					childNames := self directChildNamesOf: location.
					self deny: (result at: #isError ifAbsent: false).
					self assert: (self summaryFrom: result) equals: ('Repository {1} has uncommitted changes.' format: { repositoryName }).
					self assertCollection: data keys hasSameElements: #( imageModifiedPackages ).
					self assert: (data at: #imageModifiedPackages) equals: { packageName }.
					self deny: (childNames anySatisfy: [ :each | each includesSubstring: packageName ]) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiscardCleanRepositoryDoesNothing [

	| data repository result |
	repository := self newTestRepositoryNamed: 'MCP Discard Clean Test Repository'.
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_change_discard' withArguments: { (#repository -> repository name) } asDictionary.
			data := self dataFrom: result.
			self deny: (result at: #isError ifAbsent: [ false ]).
			self assert: (self summaryFrom: result) equals: 'Repository MCP Discard Clean Test Repository had no changes to discard.'.
			self assertEmpty: data.
			self assert: repository actionLog asArray equals: #(  ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiscardClearsImageModifiedPackages [

	| data repository result |
	repository := self newTestRepositoryNamed: 'MCP Discard Package Only Test Repository'.
	repository modifiedPackageNames: #( 'MCP-Test-Dirty' ).
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_change_discard' withArguments: { (#repository -> repository name) } asDictionary.
			data := self dataFrom: result.
			self deny: (result at: #isError ifAbsent: [ false ]).
			self assert: (self summaryFrom: result) equals: 'Discarded the changes of repository MCP Discard Package Only Test Repository.'.
			self assertCollection: data keys hasSameElements: #( discardedPackages ).
			self assert: (data at: #discardedPackages) equals: #( 'MCP-Test-Dirty' ).
			self assertEmpty: repository modifiedPackages.
			self assert: repository actionLog asArray equals: #( 'discard' ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiscardNamesNoPackageForAnUnregisteredDirectory [
	"A discard reverts the image and writes no file, so files written by hand remain and the call fails. The paths left are named as paths: a directory is never read as a package."

	| details location packageName repositoryName result |
	repositoryName := 'MCP Discard Unregistered Directory Test'.
	packageName := 'MCPToolRepositoryOperationDiscardUnregisteredPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestDiscardUnregisteredDirectory'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationDiscardUnregisteredClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: nil
						packages: { packageName }.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self write: '# Zoo' to: location / 'README.md'.
					self write: 'x' to: location / 'src' / 'X' / 'a.st'.
					result := self callToolNamed: 'repository_change_discard' withArguments: { (#repository -> repositoryName) } asDictionary.
					self assert: (self resultIndicatesError: result).
					details := self errorFrom: result.
					self assert: (details at: #errorCode) equals: 'RepositoryDiscardIncomplete'.
					self assertEmpty: (details at: #remainingPackageNames).
					self assert: ((details at: #remainingPaths) includes: 'README.md') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiscardNamesThePackagesIcebergStillMarks [
	"When no file is left changed but Iceberg still marks packages modified after a discard, those packages are what the failure names."

	| error repository |
	repository := self newTestRepositoryNamed: 'MCP Discard Marks Remain Test Repository'.
	repository modifiedPackageNames: #( 'MCP-Test-Dirty' ).
	self
		withRegisteredRepository: repository
		do: [ error := self capture: [ MCPRepositoryWorkingCopyCommand new assertRepositoryCleanAfterDiscard: repository ] ].
	self assert: error errorCode equals: 'RepositoryDiscardIncomplete'.
	self assert: error messageText equals: 'Repository changes remain after discard: Iceberg still marks MCP-Test-Dirty as modified.'
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiscardNamesThePackagesIcebergStillMarksBesideThePathsLeft [
	"A package Iceberg still marks modified after a discard is named even when files are left too and none of them lies in that package."

	| error location repository |
	repository := self newTestRepositoryNamed: 'MCP Discard Marks And Paths Remain Test Repository'.
	repository modifiedPackageNames: #( 'MCP-Test-Dirty' ).
	location := repository location asFileReference.
	self withRegisteredRepository: repository do: [
			self shellCommand: 'git init --quiet ' , (self shellQuote: location pathString).
			self write: 'x' to: location / 'notes.txt'.
			error := self capture: [ MCPRepositoryWorkingCopyCommand new assertRepositoryCleanAfterDiscard: repository ] ].
	self assert: error errorCode equals: 'RepositoryDiscardIncomplete'.
	self
		assert: error messageText
		equals:
		'Repository changes remain after discard: notes.txt (untracked). Discard reverts the image and leaves the checkout''s files as they are; it does not restore a changed file or delete an untracked one. Iceberg still marks MCP-Test-Dirty as modified.'
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiscardNamesWhatRemainsAndWhatGitDoesNotTrack [
	"Discard reverts the image and leaves the checkout's files as they are, so a file changed or added by hand remains and the call fails. The failure names each path that remains, and marks those git does not track."

	| location packageName repositoryName result |
	repositoryName := 'MCP Discard Names What Remains Test'.
	packageName := 'MCPToolRepositoryOperationDiscardRemainsPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestDiscardRemains'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationDiscardRemainsClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self write: '# Notes' to: location / 'README.md'.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self write: '# Notes, changed' to: location / 'README.md'.
					self write: 'x' to: location / 'notes.txt'.
					result := self callToolNamed: 'repository_change_discard' withArguments: { (#repository -> repositoryName) } asDictionary.
					self assert: (self resultIndicatesError: result).
					self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryDiscardIncomplete'.
					self
						assert: (self summaryFrom: result)
						equals:
						'Repository changes remain after discard: README.md, notes.txt (untracked). Discard reverts the image and leaves the checkout''s files as they are; it does not restore a changed file or delete an untracked one.' ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiscardReadsItsRequest [

	| request tool |
	tool := MCPToolDiscardRepositoryChanges new.
	request := tool requestFromToolCallArguments: { (#repository -> 'MCP') } asDictionary.

	self assert: (tool mutationActionFor: request checked: true) equals: 'discard'
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testDiscardRefusesWhenGitMovedHeadOutsideTheImage [
	"Iceberg reverts the image to the commit it refers to; after a commit made outside the image, that would undo the commit in the image, so discard refuses and changes nothing."

	| className location packageName repositoryName result |
	repositoryName := 'MCP Discard Behind Head Test'.
	packageName := 'MCPToolRepositoryOperationDiscardBehindPackage'.
	className := 'MCPToolRepositoryOperationDiscardBehindClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestDiscardBehind'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self commitProbeOutsideTheImageTo: location / 'src' / packageName / (className , '.class.st').
					(self classNamed: className) compile: 'other ^ 2' classified: 'probing'.
					result := self callToolNamed: 'repository_change_discard' withArguments: { (#repository -> repositoryName) } asDictionary.
					self assert: (self resultIndicatesError: result).
					self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryReferenceBehindHead'.
					self assert: ((self classNamed: className) includesSelector: #other) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportAndReloadUseTheFormatTheCheckoutDeclares [

	| className data location packageDirectory packageName repository repositoryName result |
	repositoryName := 'MCP Repository Command Filetree Test'.
	packageName := 'MCPToolRepositoryOperationFiletreePackage'.
	className := 'MCPToolRepositoryOperationFiletreeClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestFiletree'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					repository workingCopy repositoryProperties fileFormatId: #filetree.
					(self classNamed: className) compile: 'filetreeOnlyValue ^ 42' classified: 'tests'.
					result := self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					data := self dataFrom: result.
					packageDirectory := location / (packageName , '.package').
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: packageDirectory exists description: 'A filetree checkout keeps the package in a .package directory.'.
					self deny: (location / packageName) exists description: 'Exporting must not leave a Tonel tree beside the filetree source.'.
					self assert: (packageDirectory / (className , '.class') / 'instance' / 'filetreeOnlyValue.st') exists.
					self assert: (data at: #packages) asArray equals: { packageName }.
					self assert: ((data at: #written) includes: ('{1}.package/' format: { packageName })).
					self
						deny: (location / '.filetree') exists
						description: 'Exporting must not leave a filetree marker at the root of the checkout.'.
					self commitAllIn: location message: 'Export filetree source'.
					(self classNamed: className) removeSelector: #filetreeOnlyValue.
					result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self
						assert: ((self classNamed: className) includesSelector: #filetreeOnlyValue)
						description: 'Reloading a filetree checkout must restore what its files hold.'.
					self
						deny: (location / '.filetree') exists
						description: 'Reading the source must not leave a filetree marker at the root of the checkout.' ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportBeforeTheFirstCommitCountsTheOtherFiles [
	"Before the first commit, git sees every file of the checkout: what earlier exports wrote and what was written by hand. The answer counts those export did not write this time rather than naming them, and once a commit holds them it names what changed since."

	| className data location packageName repositoryName result |
	repositoryName := 'MCP Export Before First Commit Test'.
	packageName := 'MCPToolRepositoryOperationFirstCommitPackage'.
	className := 'MCPToolRepositoryOperationFirstCommitClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportFirstCommit'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self write: '# Zoo' to: location / 'README.md'.
					(self classNamed: className) compile: 'probe ^ 1' classified: 'probing'.
					result := self exportRepositoryNamed: repositoryName.
					data := self dataFrom: result.
					self
						assert: (self summaryFrom: result)
						equals:
							('Exported repository {1}: wrote {2}, not committed yet. The branch has no commit yet, so git counts {3} other files as uncommitted.'
								 format: {
										 repositoryName.
										 packageName.
										 ((self filePathsIn: location) size - 1) }).
					self deny: (data includesKey: #alsoUncommitted).
					self assert: (data at: #alsoUncommittedCount) equals: (self filePathsIn: location) size - 1.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self write: '# Zoo again' to: location / 'README.md'.
					(self classNamed: className) compile: 'probe ^ 2' classified: 'probing'.
					result := self exportRepositoryNamed: repositoryName.
					data := self dataFrom: result.
					self assert: (self summaryFrom: result) equals: ('Exported repository {1}: wrote {2}, not committed yet.' format: {
								 repositoryName.
								 packageName }).
					self assert: (data at: #alsoUncommitted) asArray equals: #( 'README.md' ).
					self deny: (data includesKey: #alsoUncommittedCount) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportDoesNotNameAMarkedButUnchangedPackage [
	"Iceberg marks a package on any change, a method compiled and removed again included. A mark is not a difference: export names what it wrote."

	| class className location packageName repository repositoryName result |
	repositoryName := 'MCP Export Marked Test'.
	packageName := 'MCPToolRepositoryOperationMarkedPackage'.
	className := 'MCPToolRepositoryOperationMarkedClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportMarked'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					class := self classNamed: className.
					class compile: 'probe ^ 1' classified: 'probing'.
					class removeSelector: #probe.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: (repository modifiedPackages collect: [ :each | each name ] as: Array) equals: { packageName }.
					result := self exportRepositoryNamed: repositoryName.
					self
						assert: (self summaryFrom: result)
						equals: ('Exported repository {1}: nothing to write, its files already hold what the image has.' format: { repositoryName }) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportEndsTheLinesOfAFirstExportWithLineFeeds [
	"No file says how lines end there, so they end as they do in most repositories, which git takes under any of its settings."

	| location repositoryName |
	repositoryName := 'MCP Export First Line Ends Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestFirstLineEnds'.
	self withExportPackageNamed: 'MCPLineEnds-A' className: 'MCPLineEndsAlpha' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: #( 'MCPLineEnds-A' ).
					self exportRepositoryNamed: repositoryName.
					(self filePathsIn: location) do: [ :each | self assertLinesOf: (location resolveString: each) endWith: String lf ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportEndsTheLinesOfANewFileAsItsNeighboursDo [
	"A new class takes the line ends of its package, and a new package those of the other packages."

	self lineEndingsDo: [ :lineEnding |
			self withCommittedCheckoutEndingLinesWith: lineEnding do: [ :repositoryName :location |
					self withExportPackageNamed: 'MCPLineEnds-C' className: 'MCPLineEndsGamma' do: [
							[
								self createClassNamed: 'MCPLineEndsDelta' inPackageNamed: 'MCPLineEnds-A'.
								self updateRepositoryNamed: repositoryName subdirectory: 'src' addPackages: #( 'MCPLineEnds-C' ).
								self exportRepositoryNamed: repositoryName.
								self
									assert: (self uncommittedPathsIn: location)
									equals: #( 'src/MCPLineEnds-A/MCPLineEndsDelta.class.st' 'src/MCPLineEnds-C/MCPLineEndsGamma.class.st'
										   'src/MCPLineEnds-C/package.st' ).
								(self uncommittedPathsIn: location) do: [ :each | self assertLinesOf: (location resolveString: each) endWith: lineEnding ] ]
								ensure: [ self removeClassNamed: 'MCPLineEndsDelta' ] ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportHonoursTheTonelVersionTheCheckoutPins [

	| className location packageName repository repositoryName sourceFile |
	repositoryName := 'MCP Repository Command Tonel Version Test'.
	packageName := 'MCPToolRepositoryOperationTonelVersionPackage'.
	className := 'MCPToolRepositoryOperationTonelVersionClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestTonelVersion'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					sourceFile := location / packageName / (className , '.class.st').
					self assert: sourceFile exists.
					self
						assert: (sourceFile contents includesSubstring: '#package :') = self currentTonelFormatNamesPackages
						description: 'A checkout that pins no version is written in the current Tonel format.'.
					repository workingCopy repositoryProperties at: #version put: #'1.0'.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					self
						deny: (sourceFile contents includesSubstring: '#package :')
						description: 'A checkout pinned to Tonel 1.0 must not be written in the version 3 format.' ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportKeepsAFileNameThatDiffersFromItsClassOnlyInCase [
	"The writer names a file as its class. On a disk that ignores case, git does not see that rename, and the export would do it again after every checkout."

	| path |
	path := 'src/MCPLineEnds-A/MCPLineEndsALPHA.class.st'.
	self withCommittedCheckoutEndingLinesWith: String lf do: [ :repositoryName :location |
			| paths |
			self git: 'mv src/MCPLineEnds-A/MCPLineEndsAlpha.class.st ' , path in: location.
			self commitAllIn: location message: 'Name a file otherwise'.
			self adoptHeadOf: repositoryName.
			paths := self filePathsIn: location.
			self assert: (paths includes: path).
			self
				assert: (self summaryFrom: (self exportRepositoryNamed: repositoryName))
				equals: 'Exported repository ' , repositoryName , ': nothing to write, its files already hold what the image has.'.
			self assert: (self filePathsIn: location) equals: paths.
			self assertEmpty: (self uncommittedPathsIn: location).
			self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
			self assert: ((self dataFrom: (self exportRepositoryNamed: repositoryName)) at: #written) asArray equals: { path }.
			self assert: (self filePathsIn: location) equals: paths.
			self assert: (self uncommittedPathsIn: location) asArray equals: { path } ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportKeepsAnOrderOnlyRewriteOutOfWritten [
	"A committed class file whose methods are not in the writer's order is written back as it was, so export wrote nothing."

	| class className committed file location packageName repositoryName result |
	repositoryName := 'MCP Export Order Only Test'.
	packageName := 'MCPToolRepositoryOperationOrderOnlyPackage'.
	className := 'MCPToolRepositoryOperationOrderOnlyClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportOrderOnly'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					class := self classNamed: className.
					class compile: 'alpha ^ 1' classified: 'probing'.
					class compile: 'beta ^ 2' classified: 'probing'.
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					file := location / 'src' / packageName / (className , '.class.st').
					committed := self tonelSource: file contents withFirstTwoMethodsSwapped: true.
					self write: committed to: file.
					self commitAllIn: location message: 'Keep the methods in another order'.
					result := self exportRepositoryNamed: repositoryName.
					self
						assert: (self summaryFrom: result)
						equals: ('Exported repository {1}: nothing to write, its files already hold what the image has.' format: { repositoryName }).
					self assert: (file binaryReadStreamDo: [ :stream | stream upToEnd ]) equals: committed utf8Encoded ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportKeepsTheCommittedFormatOfARootNamedByADot [
	"The commit keeps its packages at the root and says their format there. The repository names that root by a dot, and the format is still the committed one, whatever the checkout says since."

	| location repository repositoryName result |
	repositoryName := 'MCP Export Root Format Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportRootFormat'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self write: '{ ''srcDirectory'' : '''' }' to: location / '.project'.
			self write: '{ #format : #tonel }' to: location / '.properties'.
			self commitAllIn: location message: 'Keep the packages at the root'.
			result := self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self updateRepositoryNamed: repositoryName subdirectory: '.' addPackages: #(  ).
			self write: '{ #format : #filetree }' to: location / '.properties'.
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self assert: (MCPRepositoryCommand new sourceWriterClassFor: repository) id asString equals: 'tonel' ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportKeepsTheFiletreeOfACheckoutOlderThanProjectFiles [
	"A checkout with FileTree packages and no .properties stays in FileTree: its packages say the format no file declares."

	| location packageName repositoryName result |
	repositoryName := 'MCP Export Legacy Filetree Test'.
	packageName := 'MCPToolRepositoryOperationExportFiletreePackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportLegacyFiletree'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationExportFiletreeClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self attachReadmeOnlyCheckoutNamed: repositoryName location: location.
					self write: '' to: location / 'repository' / 'Older.package' / '.filetree'.
					self updateRepositoryNamed: repositoryName subdirectory: 'repository' addPackages: { packageName }.
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (location / 'repository' / (packageName , '.package')) isDirectory.
					self assert: ((STON fromString: (location / 'repository' / '.properties') contents) at: #format) equals: #filetree ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportKeepsTheFormerNameTheFilesGiveAClass [
	"Pharo keeps the former name of a class it renamed. The files may use that name, and a change elsewhere in the package is no reason to rename their file."

	self withClassOfTwoNamesInFilesDo: [ :repositoryName :location |
			| former |
			former := 'src/MCPTwoNamesPackage/MCPTwoNamesOld.extension.st'.
			self compile: 'other' answering: '3' in: 'MCPTwoNamesOther'.
			self
				assert: ((self dataFrom: (self exportRepositoryNamed: repositoryName)) at: #written) asArray
				equals: #( 'src/MCPTwoNamesPackage/MCPTwoNamesOther.class.st' ).
			self assert: (self uncommittedPathsIn: location) asArray equals: #( 'src/MCPTwoNamesPackage/MCPTwoNamesOther.class.st' ).
			self commitAllIn: location message: 'Take the change'.
			(self classNamed: 'MCPTwoNamesNew') compile: 'probe ^ 22' classified: '*MCPTwoNamesPackage'.
			self exportRepositoryNamed: repositoryName.
			self assert: (self uncommittedPathsIn: location) asArray equals: { former }.
			self assert: ((location resolveString: former) contents includesSubstring: 'MCPTwoNamesOld >> probe') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportKeepsTheMarkOfAChangeHeadLacks [
	"Export writes files and moves neither the image nor the commit it refers to, so what the image holds and HEAD lacks stays marked."

	| className location packageName repository repositoryName |
	repositoryName := 'MCP Export Keeps Mark Test'.
	packageName := 'MCPToolRepositoryOperationExportKeepsPackage'.
	className := 'MCPToolRepositoryOperationExportKeepsClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportKeeps'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assertEmpty: repository modifiedPackages.
					(self classNamed: className) compile: 'probe ^ 1' classified: 'probing'.
					self exportRepositoryNamed: repositoryName.
					self assert: (repository modifiedPackages collect: [ :each | each name ] as: Array) equals: { packageName }.
					self assert: (repository workingCopy diffToReferenceCommit includesPackageNamed: packageName) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportKeepsTheTonel3TheCheckoutHolds [
	"Pharo 12 and later write Tonel 3, which names the package and tag of a class. Pharo 11 writes Tonel 1 unless told otherwise, and Pharo 10 knows no other version. Written from any of them, the files the later versions wrote stay byte for byte, though another package of the checkout is still Tonel 1 and the class comment holds a definition."

	| class className expected location packageName repositoryName |
	repositoryName := 'MCP Repository Command Tonel 3 Test'.
	packageName := 'MCPToolRepositoryOperationTonel3Package'.
	className := 'MCPToolRepositoryOperationTonel3Class'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestTonel3'.
	expected := self tonel3FilesOfClassNamed: className inPackageNamed: packageName.
	self withExportPackageNamed: packageName className: className do: [
			class := self classNamed: className.
			[
				self withoutEpiceaDuring: [
						class comment: (String cr join: #( 'A probe whose comment holds a "definition":'
						    'Class {' '}' )).
						class compile: (String cr join: #( 'probe' '' '	^ 1' )) classified: 'probing'.
						class class compile: (String cr join: #( 'classProbe' '' '	^ 2' )) classified: 'probing'.
						self class compile: (String cr join: #( 'tonel3ProbeB' '' '	^ #b' )) classified: '*' , packageName.
						self class compile: (String cr join: #( 'tonel3ProbeA' '' '	^ #a' )) classified: '*' , packageName ].
				self withCleanRepositoryNamed: repositoryName location: location do: [
						self callToolNamed: 'repository_create' withArguments: {
								(#repository -> repositoryName).
								(#location -> location pathString).
								(#packages -> { packageName }) } asDictionary.
						expected keysAndValuesDo: [ :name :contents | self write: contents to: location / packageName / name ].
						self
							write: (String lf join:
									 #( 'Class {' '	#name : #MCPToolRepositoryOperationTonel1Class,' '	#superclass : #Object,' '	#category : #MCPToolRepositoryOperationTonel1Package'
									    '}' '' ))
							to: location / 'MCPToolRepositoryOperationTonel1Package' / 'MCPToolRepositoryOperationTonel1Class.class.st'.
						self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
						self assertCollection: ((location / packageName) children collect: [ :each | each basename ]) hasSameElements: expected keys.
						expected keysAndValuesDo: [ :name :contents | self assert: (location / packageName / name) contents equals: contents ] ] ]
				ensure: [ #( #tonel3ProbeA #tonel3ProbeB ) do: [ :each | self removeSelector: each from: self class ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportLeavesAProjectFileSayingTheSameAlone [
	"Iceberg writes .project in its own layout. A file that says the same in another, as its project wrote it, keeps its bytes, so a commit carries no change nobody made."

	| compact location packageName repositoryName result |
	repositoryName := 'MCP Export Same Project File Test'.
	packageName := 'MCPToolRepositoryOperationSameProjectPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportSameProjectFile'.
	compact := '{ ''srcDirectory'' : ''src'' }' , String lf.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationSameProjectClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					(location / '.project') ensureDelete.
					location / '.project' writeStreamDo: [ :stream | stream nextPutAll: compact ].
					result := self exportRepositoryNamed: repositoryName.
					self assert: (location / '.project') contents equals: compact.
					self deny: (((self dataFrom: result) at: #written ifAbsent: [ #(  ) ]) includes: '.project') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportLeavesAPropertiesFileSayingTheSameAlone [
	"A .properties that says what the image declares, in another layout than Iceberg's, keeps its bytes, so a commit carries no change nobody made."

	| compact location packageName repositoryName result |
	repositoryName := 'MCP Export Same Properties File Test'.
	packageName := 'MCPToolRepositoryOperationSamePropertiesPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportSamePropertiesFile'.
	compact := '{ #format : #tonel }' , String lf.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationSamePropertiesClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self write: compact to: location / 'src' / '.properties'.
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (location / 'src' / '.properties') contents equals: compact.
					self deny: (((self dataFrom: result) at: #written ifAbsent: [ #(  ) ]) includes: 'src/.properties') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportLeavesOutFilesItDidNotWrite [
	"Files written by hand are what git sees, not what export wrote: they are left uncommitted, and no directory is read as a package."

	| data location packageName repositoryName result |
	repositoryName := 'MCP Export Hand Written Test'.
	packageName := 'MCPToolRepositoryOperationHandWrittenPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportHandWritten'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationHandWrittenClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self write: '# Zoo' to: location / 'README.md'.
					self write: 'x' to: location / 'src' / 'Other' / 'x.st'.
					result := self exportRepositoryNamed: repositoryName.
					data := self dataFrom: result.
					self
						assert: (self summaryFrom: result)
						equals: ('Exported repository {1}: nothing to write, its files already hold what the image has.' format: { repositoryName }).
					self assert: (data at: #alsoUncommitted) asArray equals: #( 'README.md' 'src/Other/x.st' ).
					self deny: (data includesKey: #packages) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportNamesAMethodThatPharoRewrote [
	"Pharo rewrote the sender of a deprecated name because the code said to. The change is written with the others, so the answer names the method, once, and how to put it back."

	| class expected packageName repositoryName |
	repositoryName := 'MCP Export Rewritten Test'.
	packageName := 'MCPToolRepositoryOperationRewrittenPackage'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationRewrittenClass' do: [
			| location |
			class := self classNamed: 'MCPToolRepositoryOperationRewrittenClass'.
			self ensureDeprecatedNameFixtureIn: class.
			location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportRewritten'.
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self assertEmpty: (self warningsFrom: (self exportRepositoryNamed: repositoryName)).
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					self withSenderRewritingDuring: [
							[ class new perform: #sender ]
								on: Deprecation
								do: [ :deprecation | deprecation resume: deprecation defaultAction ] ].
					self assert: ((class >> #sender) sourceCode includesSubstring: 'newName').
					expected := { ('Pharo itself rewrote {1}, because the code sent a deprecated name while it ran. method_restore puts a method back as it was.'
						             format: { (class >> #sender) printString }) }.
					self
						assert:
							(self warningsFrom:
								 (self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary)) asArray
						equals: expected.
					self assert: (self warningsFrom: (self exportRepositoryNamed: repositoryName)) asArray equals: expected.
					self assertEmpty: (self warningsFrom: (self exportRepositoryNamed: repositoryName)) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportNamesTheFilesItDeleted [
	"The writer writes a package's directory again from what the image holds, so the file of a class the image no longer has is deleted, and export names it."

	| data location packageName removedClassName repositoryName result |
	repositoryName := 'MCP Export Deleted Test'.
	packageName := 'MCPToolRepositoryOperationDeletedPackage'.
	removedClassName := 'MCPToolRepositoryOperationDeletedLaterClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportDeleted'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationDeletedClass' do: [
			[
				self createClassNamed: removedClassName inPackageNamed: packageName.
				self withCleanRepositoryNamed: repositoryName location: location do: [
						self
							createRepositoryNamed: repositoryName
							location: location
							subdirectory: 'src'
							packages: { packageName }.
						self exportRepositoryNamed: repositoryName.
						self commitRepositoryNamed: repositoryName message: 'Write the package'.
						self removeClassNamed: removedClassName.
						result := self exportRepositoryNamed: repositoryName.
						data := self dataFrom: result.
						self assert: (data at: #deleted) asArray equals: { ('src/{1}/{2}.class.st' format: {
									 packageName.
									 removedClassName }) }.
						self assert: (data at: #packages) asArray equals: { packageName }.
						self deny: (data includesKey: #written) ] ] ensure: [ self removeClassNamed: removedClassName ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportNamesTheFilesItWrote [
	"Export compares the files it may write before and after writing them. A package directory it creates is named once, as git names an untracked directory, and every path counts from the checkout root. The export runs with no author's name, as in a fresh image: Pharo before 13 asks for one when it writes a package, and nobody is there to give it."

	| data location packageName repositoryName result written |
	repositoryName := 'MCP Repository Command Export Test'.
	packageName := 'MCPToolRepositoryOperationExportPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExport'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationExportClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					result := self class environment
						          at: #Author
						          ifPresent: [ :author | author useAuthor: nil during: [ self exportRepositoryNamed: repositoryName ] ]
						          ifAbsent: [ self exportRepositoryNamed: repositoryName ].
					data := self dataFrom: result.
					self assert: (self summaryFrom: result) equals: ('Exported repository {1}: wrote {2}, not committed yet.' format: {
								 repositoryName.
								 packageName }).
					written := OrderedCollection with: '.project' with: ('src/{1}/' format: { packageName }).
					(location / 'src' / '.properties') exists ifTrue: [ written add: 'src/.properties' ].
					self assert: (data at: #written) asArray equals: written asArray sort.
					self assert: (data at: #packages) asArray equals: { packageName }.
					self assertCollection: data keys hasSameElements: #( packages written ) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportOfAChangedMethodKeepsTheOrderOfTheOthers [
	"The writer sorts the methods. The file keeps them in another order, so its diff would hold every method that moves."

	self withCommittedCheckoutEndingLinesWith: String crlf do: [ :repositoryName :location |
			| committed file |
			file := location / 'src' / 'MCPLineEnds-A' / 'MCPLineEndsAlpha.class.st'.
			committed := (self tonelSource: (file contents withLineEndings: String lf) withFirstTwoMethodsSwapped: true) withLineEndings:
				             String crlf.
			self write: committed to: file.
			self commitAllIn: location message: 'Keep the methods in another order'.
			self adoptHeadOf: repositoryName.
			self compile: 'one' answering: '11' in: 'MCPLineEndsAlpha'.
			self compile: 'three' answering: '3' in: 'MCPLineEndsAlpha'.
			self deny: (self resultIndicatesError: (self exportRepositoryNamed: repositoryName)).
			self assert: (self git: 'diff --numstat' in: location) equals: (String streamContents: [ :stream |
						 stream
							 << '6';
							 tab;
							 << '1';
							 tab;
							 << 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st' ]) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportOfAnUnchangedImageChangesNoFile [
	"Whatever ends the lines of the files, and whatever the system the image runs on writes by itself."

	self lineEndingsDo: [ :lineEnding |
			self withCommittedCheckoutEndingLinesWith: lineEnding do: [ :repositoryName :location |
					| result |
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assertEmpty: (self uncommittedPathsIn: location).
					self assertEmpty: (self dataFrom: result) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportOfAnUnchangedRepositoryWritesNothing [
	"Writing what the files already hold changes no byte, so the second export names nothing it wrote. The branch has no commit yet, so what the first wrote is left uncommitted with every other file, and the answer counts them."

	| data location packageName repositoryName result uncommittedCount |
	repositoryName := 'MCP Export Unchanged Test'.
	packageName := 'MCPToolRepositoryOperationUnchangedPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportUnchanged'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationUnchangedClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					result := self exportRepositoryNamed: repositoryName.
					data := self dataFrom: result.
					uncommittedCount := (self filePathsIn: location) size.
					self
						assert: (self summaryFrom: result)
						equals:
							('Exported repository {1}: nothing to write, its files already hold what the image has. The branch has no commit yet, so git counts its {2} files as uncommitted.'
								 format: {
										 repositoryName.
										 uncommittedCount }).
					self assertCollection: data keys hasSameElements: #( alsoUncommittedCount ).
					self assert: (data at: #alsoUncommittedCount) equals: uncommittedCount ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportOfOneMethodChangesOnlyItsLines [

	| path |
	path := 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st'.
	self lineEndingsDo: [ :lineEnding |
			self withCommittedCheckoutEndingLinesWith: lineEnding do: [ :repositoryName :location |
					self compile: 'one' answering: '10' in: 'MCPLineEndsAlpha'.
					self exportRepositoryNamed: repositoryName.
					self assert: (self uncommittedPathsIn: location) equals: { path }.
					self assert: (self git: 'diff --numstat' in: location) equals: (String tab join: {
								 '1'.
								 '1'.
								 path }).
					self assert: (self changeListPathsOf: repositoryName) equals: { path } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportReadsABaselineTheImageLacksFromTheCheckout [
	"A baseline the image did not load is read from the checkout: it belongs to the repository, as does the package it declares for Pharo 10, so export says nothing of either; a registered package no baseline declares still gets the hint."

	| baselineName location packageName platformPackageName repositoryName result stalePackageName |
	repositoryName := 'MCP Export Unloaded Baseline Test'.
	packageName := 'MCPToolRepositoryOperationUnloadedBaselinePackage'.
	baselineName := 'BaselineOfMCPToolRepositoryOperationUnloaded'.
	platformPackageName := 'MCPToolRepositoryOperationUnloadedBaselinePharo10Package'.
	stalePackageName := 'MCPToolRepositoryOperationUnloadedBaselineStalePackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportUnloadedBaseline'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationUnloadedBaselineClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self write: ('Package \{ #name : ''{1}'' \}' format: { baselineName }) to: location / 'src' / baselineName / 'package.st'.
					self
						write: ('Class \{
	#name : ''{1}'',
	#superclass : ''BaselineOf'',
	#category : ''{1}''
\}

\{ #category : ''baselines'' \}
{1} >> baseline: spec [

	spec for: #''pharo10.x'' do: [ spec package: ''{2}'' ]
]
' format: {
									 baselineName.
									 platformPackageName })
						to: location / 'src' / baselineName / (baselineName , '.class.st').
					self callToolNamed: 'repository_update' withArguments: {
							(#repository -> repositoryName).
							(#addPackages -> {
								 baselineName.
								 platformPackageName.
								 stalePackageName }) } asDictionary.
					result := self exportRepositoryNamed: repositoryName.
					self
						assert: (self warningsFrom: result) asArray
						equals:
							{ ('{1} is registered in repository {2} but not in the image, so export did not write it; its files in the checkout are left as they are. If it no longer belongs to the repository, repository_update removePackages drops it.'
								 format: {
										 stalePackageName.
										 repositoryName }) } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportReadsTheFormatAgainAfterACorrection [
	"The format of a source directory with no commit is read when a call needs it, and the file that says it can be written or corrected after that."

	| location packageName repositoryName result |
	repositoryName := 'MCP Export Corrected Format Test'.
	packageName := 'MCPToolRepositoryOperationCorrectedFormatPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportCorrectedFormat'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationCorrectedFormatClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self attachReadmeOnlyCheckoutNamed: repositoryName location: location.
					self updateRepositoryNamed: repositoryName subdirectory: 'src' addPackages: { packageName }.
					self callToolNamed: 'repository_change_list' withArguments: { (#repository -> repositoryName) } asDictionary.
					self write: '{ #format : #Tonel }' to: location / 'src' / '.properties'.
					result := self exportRepositoryNamed: repositoryName.
					self assert: (self resultIndicatesError: result).
					self write: '{ #format : #filetree }' to: location / 'src' / '.properties'.
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (location / 'src' / (packageName , '.package')) isDirectory.
					self assert: ((STON fromString: (location / 'src' / '.properties') contents) at: #format) equals: #filetree ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportReadsTheFormatDeclaredSinceAttach [
	"A checkout attached with a README only has nothing that says its format, and Iceberg takes its commit for one older than .project, in FileTree. The .project and .properties written since are not committed yet, and still say the format; a restart of the image changes nothing of that, as Iceberg keeps its guess."

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Export Declared Since Attach Test'.
	packageName := 'MCPToolRepositoryOperationDeclaredSinceAttachPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportDeclaredSinceAttach'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationDeclaredSinceAttachClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self attachReadmeOnlyCheckoutNamed: repositoryName location: location.
					self write: '{ ''srcDirectory'' : ''src'' }' to: location / '.project'.
					self write: '{ #format : #tonel, #version : ''1.0'' }' to: location / 'src' / '.properties'.
					self updateRepositoryNamed: repositoryName subdirectory: 'src' addPackages: { packageName }.
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (location / 'src' / packageName / 'package.st') exists.
					self assert: (STON fromString: (location / 'src' / '.properties') contents) equals: (Dictionary new
							 at: #format put: #tonel;
							 at: #version put: '1.0';
							 yourself).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: repository properties writerClass id asString equals: 'tonel' ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportReadsTheFormatOfTheSourceDirectoryInUse [
	"HEAD keeps src, which its .project names, in FileTree, and another source directory in Tonel. Each is written in its own format, whichever the repository uses."

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Export Second Format Test'.
	packageName := 'MCPToolRepositoryOperationSecondFormatPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportSecondFormat'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationSecondFormatClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
					self write: '{ ''srcDirectory'' : ''src'' }' to: location / '.project'.
					self write: '{ #format : #filetree }' to: location / 'src' / '.properties'.
					self write: '{ #format : #tonel }' to: location / 'interop' / 'src' / '.properties'.
					self commitAllIn: location message: 'Say two formats'.
					result := self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self updateRepositoryNamed: repositoryName subdirectory: 'interop/src' addPackages: { packageName }.
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (location / 'interop' / 'src' / packageName / 'package.st') exists.
					self assert: ((STON fromString: (location / 'interop' / 'src' / '.properties') contents) at: #format) equals: #tonel.
					self updateRepositoryNamed: repositoryName subdirectory: './src' addPackages: #(  ).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: (MCPRepositoryCommand new sourceWriterClassFor: repository) id asString equals: 'filetree' ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportRefusesARepositoryWithoutPackages [
	"A repository that registers no package gives export nothing to write. It refuses before writing, so neither the files nor what git sees change."

	| file location repositoryName result statusBefore |
	repositoryName := 'MCP Export Without Packages Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportWithoutPackages'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			location ensureCreateDirectory.
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self callToolNamed: 'repository_attach' withArguments: {
					(#repository -> repositoryName).
					(#location -> location pathString) } asDictionary.
			file := location / 'src' / 'X' / 'a.st'.
			self write: 'x' to: file.
			statusBefore := self git: 'status --porcelain=v1 --untracked-files=all' in: location.
			result := self exportRepositoryNamed: repositoryName.
			self assert: (self resultIndicatesError: result).
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryHasNoPackages'.
			self
				assert: (self summaryFrom: result)
				equals:
					('Repository {1} has no packages, so export has nothing to write. Add them with repository_update addPackages, then export again.'
						 format: { repositoryName }).
			self assert: (self git: 'status --porcelain=v1 --untracked-files=all' in: location) equals: statusBefore.
			self assert: (self filePathsIn: location) equals: #( 'src/X/a.st' ).
			self assert: file contents equals: 'x' ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportRefusesWhenNoRegisteredPackageIsInTheImage [

	| absentPackageName location repositoryName result |
	repositoryName := 'MCP Export Absent Packages Test'.
	absentPackageName := 'MCPToolRepositoryOperationAbsentPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportAbsentPackages'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self
				createRepositoryNamed: repositoryName
				location: location
				subdirectory: 'src'
				packages: #(  ).
			self callToolNamed: 'repository_update' withArguments: {
					(#repository -> repositoryName).
					(#addPackages -> { absentPackageName }) } asDictionary.
			result := self exportRepositoryNamed: repositoryName.
			self assert: (self resultIndicatesError: result).
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'RepositoryPackagesNotInImage'.
			self
				assert: (self summaryFrom: result)
				equals:
					('None of the packages repository {1} registers is in the image: {2}. Export has nothing to write; repository_update removePackages and addPackages correct the list.'
						 format: {
								 repositoryName.
								 absentPackageName }) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportRenamesTheFileOfAClassRenamedOnlyInCase [

	| renamed |
	renamed := 'MCPLineEndsALPHA'.
	self withCommittedCheckoutEndingLinesWith: String lf do: [ :repositoryName :location |
			[
				| names |
				(self classNamed: 'MCPLineEndsAlpha') rename: renamed.
				self exportRepositoryNamed: repositoryName.
				names := self filePathsIn: location.
				self assert: (names includes: 'src/MCPLineEnds-A/MCPLineEndsALPHA.class.st').
				self deny: (names includes: 'src/MCPLineEnds-A/MCPLineEndsAlpha.class.st') ] ensure: [ self removeClassNamed: renamed ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportRewritesAPropertiesFileSayingAnotherFormat [
	"Export writes its packages in the format HEAD declares, so a .properties naming another would have readers take them for what they are not."

	| location packageName repositoryName result |
	repositoryName := 'MCP Export Other Properties File Test'.
	packageName := 'MCPToolRepositoryOperationOtherPropertiesPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportOtherPropertiesFile'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationOtherPropertiesClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitAllIn: location message: 'Export the package'.
					result := self callToolNamed: 'repository_head_adopt' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self
						write: '{ #format : #filetree, #comment : ''a longer file than the one export writes'' }' , String lf
						to: location / 'src' / '.properties'.
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (STON fromString: (location / 'src' / '.properties') contents) equals: (Dictionary new
							 at: #format put: #tonel;
							 yourself).
					self assert: (((self dataFrom: result) at: #written) includes: 'src/.properties') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportRewritesAShorterProjectFileWhole [

	| location packageName repositoryName |
	repositoryName := 'MCP Export Shorter Project File Test'.
	packageName := 'MCPToolRepositoryOperationShorterProjectPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportShorterProjectFile'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationShorterProjectClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#subdirectory -> 'repository').
							(#packages -> { packageName }) } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					self callToolNamed: 'repository_update' withArguments: {
							(#repository -> repositoryName).
							(#subdirectory -> 'src') } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					self assert: ((STON fromString: (location / '.project') contents) at: 'srcDirectory') equals: 'src'.
					self assert: ((location / '.project') contents occurrencesOf: $}) equals: 1 ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportSaysNothingOfAPackageItsBaselineDeclaresForAnotherPlatform [
	"A package the baseline declares only for Pharo 10 belongs to the repository though no image of a later version holds it, so export says nothing of it; a registered package no baseline declares still gets the hint. Iceberg knows a baseline by its package's name."

	| baselineName location packageName platformPackageName repositoryName result stalePackageName |
	repositoryName := 'MCP Export Platform Package Test'.
	packageName := 'MCPToolRepositoryOperationPlatformPackage'.
	baselineName := 'BaselineOfMCPToolRepositoryOperationPlatform'.
	platformPackageName := 'MCPToolRepositoryOperationPlatformPharo10Package'.
	stalePackageName := 'MCPToolRepositoryOperationPlatformStalePackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportPlatformPackage'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationPlatformClass' do: [
			self withExportPackageNamed: baselineName className: baselineName do: [
					self withoutEpiceaDuring: [
							(self class environment at: baselineName asSymbol)
								compile: ('baseline: spec
	spec for: #common do: [ spec package: ''{1}'' ].
	spec for: #''pharo10.x'' do: [ spec package: ''{2}'' with: [ spec requires: #( ''{1}'' ) ] ]' format: {
											 packageName.
											 platformPackageName })
								classified: 'baselines' ].
					self withCleanRepositoryNamed: repositoryName location: location do: [
							self
								createRepositoryNamed: repositoryName
								location: location
								subdirectory: 'src'
								packages: {
										packageName.
										baselineName }.
							self callToolNamed: 'repository_update' withArguments: {
									(#repository -> repositoryName).
									(#addPackages -> {
										 platformPackageName.
										 stalePackageName }) } asDictionary.
							result := self exportRepositoryNamed: repositoryName.
							self
								assert: (self warningsFrom: result) asArray
								equals:
									{ ('{1} is registered in repository {2} but not in the image, so export did not write it; its files in the checkout are left as they are. If it no longer belongs to the repository, repository_update removePackages drops it.'
										 format: {
												 stalePackageName.
												 repositoryName }) } ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportSinceABaseKeepsTheFormerNameTheFilesGiveAClass [
	"The image was built from the commit, and exports only what it changed since."

	self withClassOfTwoNamesInFilesDo: [ :repositoryName :location |
			| former |
			former := 'src/MCPTwoNamesPackage/MCPTwoNamesOld.extension.st'.
			MCPRepositoryCommand new
				keepBaseCommitId: (self git: 'rev-parse HEAD' in: location) trimBoth
				of: (IceRepository repositories detect: [ :each | each name asString = repositoryName ]).
			self compile: 'other' answering: '3' in: 'MCPTwoNamesOther'.
			self exportRepositoryNamed: repositoryName.
			self assert: (self uncommittedPathsIn: location) asArray equals: #( 'src/MCPTwoNamesPackage/MCPTwoNamesOther.class.st' ).
			(self classNamed: 'MCPTwoNamesNew') compile: 'probe ^ 22' classified: '*MCPTwoNamesPackage'.
			self exportRepositoryNamed: repositoryName.
			self assertCollection: (self uncommittedPathsIn: location) hasSameElements: {
					former.
					'src/MCPTwoNamesPackage/MCPTwoNamesOther.class.st' }.
			self assert: ((location resolveString: former) contents includesSubstring: 'MCPTwoNamesOld >> probe') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportToACheckoutThatSaysNoFormatWritesTonel [
	"Nothing in the checkout is in FileTree, so its packages take the format Iceberg gives a new project."

	| location packageName repositoryName result |
	repositoryName := 'MCP Export No Format Test'.
	packageName := 'MCPToolRepositoryOperationNoFormatPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportNoFormat'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationNoFormatClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self attachReadmeOnlyCheckoutNamed: repositoryName location: location.
					self updateRepositoryNamed: repositoryName subdirectory: 'src' addPackages: { packageName }.
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (location / 'src' / packageName / 'package.st') exists.
					self assert: (STON fromString: (location / 'src' / '.properties') contents) equals: (Dictionary new
							 at: #format put: #tonel;
							 yourself) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportToFiletreeChangesOnlyTheFilesOfWhatChanged [
	"FileTree has a file per method, and says when a comment was written, which the image may know otherwise or not at all. A method renamed on a disk that ignores case also keeps its file under the old name. None of that is a change of the image, so none of it may show in git."

	| classDirectory className location methods packageName properties repositoryName stamp |
	repositoryName := 'MCP Repository Command Filetree Churn Test'.
	packageName := 'MCPToolRepositoryOperationChurnPackage'.
	className := 'MCPToolRepositoryOperationChurnClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestChurn'.
	stamp := 'SomeoneElse 1/2/2020 10:00'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					(IceRepository repositories detect: [ :each | each name asString = repositoryName ]) workingCopy repositoryProperties
						fileFormatId: #filetree.
					(self classNamed: className) comment: 'A comment'.
					#( #changed #kept #removed ) do: [ :each | self compile: each answering: '1' in: className ].
					self exportRepositoryNamed: repositoryName.
					classDirectory := location / (packageName , '.package') / (className , '.class').
					methods := classDirectory / 'instance'.
					properties := classDirectory / 'properties.json'.
					self
						write: (properties contents copyReplaceAll: '"commentStamp" : "' with: '"commentStamp" : "' , stamp , '", "former" : "')
						to: properties.
					#( 'kepT.st' 'removeD.st' ) do: [ :each |
							| contents written |
							written := methods / each asLowercase.
							contents := written contents.
							written ensureDelete.
							self write: contents to: methods / each ].
					self commitAllIn: location message: 'Hold files another tool wrote'.
					self deny: (self resultIndicatesError:
							 (self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary)).
					self assertEmpty: (self uncommittedPathsIn: location).
					self compile: 'changed' answering: '2' in: className.
					self exportRepositoryNamed: repositoryName.
					self assert: (self uncommittedPathsIn: location) asArray equals: { ('{1}.package/{2}.class/instance/changed.st' format: {
								 packageName.
								 className }) }.
					self
						assert: ((methods entries collect: [ :each | each reference basename ]) asSortedCollection: [ :a :b | a <= b ]) asArray
						equals: #( 'changed.st' 'kepT.st' 'removeD.st' ).
					self commitAllIn: location message: 'Take the change'.
					(self classNamed: className) removeSelector: #removed.
					(self classNamed: className) addInstVarNamed: 'added'.
					self exportRepositoryNamed: repositoryName.
					self
						assertCollection: (self uncommittedPathsIn: location)
						hasSameElements: ({ 'properties.json'. 'instance/removeD.st' } collect: [ :each |
									 '{1}.package/{2}.class/{3}' format: {
											 packageName.
											 className.
											 each } ]).
					self assert: (properties contents includesSubstring: stamp) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportWarnsOfARegisteredPackageNotInTheImage [
	"Export writes the packages the image holds and says which registered ones it left alone."

	| absentPackageName data location packageName repositoryName result |
	repositoryName := 'MCP Export Warns Absent Package Test'.
	packageName := 'MCPToolRepositoryOperationWarnsPackage'.
	absentPackageName := 'MCPToolRepositoryOperationWarnsAbsentPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportWarnsAbsentPackage'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationWarnsClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self callToolNamed: 'repository_update' withArguments: {
							(#repository -> repositoryName).
							(#addPackages -> { absentPackageName }) } asDictionary.
					result := self exportRepositoryNamed: repositoryName.
					data := self dataFrom: result.
					self
						assert: (self warningsFrom: result) asArray
						equals:
							{ ('{1} is registered in repository {2} but not in the image, so export did not write it; its files in the checkout are left as they are. If it no longer belongs to the repository, repository_update removePackages drops it.'
								 format: {
										 absentPackageName.
										 repositoryName }) }.
					self assert: (data at: #written) asArray equals: {
							'.project'.
							'src/.properties'.
							('src/{1}/' format: { packageName }) }.
					self assert: (data at: #packages) asArray equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportWritesThePropertiesFileOfAnUnbornProjectAtTheRoot [
	"A checkout with no .project keeps its sources at its root, and Iceberg's own commit writes .properties there; export writes it there too, and no .project, since an unborn project has nothing to put in one."

	| location packageName repositoryName result |
	repositoryName := 'MCP Export Unborn Properties File Test'.
	packageName := 'MCPToolRepositoryOperationUnbornPropertiesPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportUnbornPropertiesFile'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationUnbornPropertiesClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
					result := self attachRepositoryNamed: repositoryName location: location pathString packages: { packageName }.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: ((STON fromString: (location / '.properties') contents) at: #format) equals: #tonel.
					self assert: (((self dataFrom: result) at: #written) includes: '.properties').
					self deny: (location / '.project') exists ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testExportWritesThePropertiesFileOfTheSourceDirectory [
	"Iceberg writes .properties only when it commits, and smalltalkCI reads a source directory without one as FileTree, so a checkout committed with git after an export must hold it: export writes the format the image declares, and names the file."

	| location packageName properties repositoryName result |
	repositoryName := 'MCP Export Properties File Test'.
	packageName := 'MCPToolRepositoryOperationPropertiesPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportPropertiesFile'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationPropertiesClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
					self write: '{ ''srcDirectory'' : ''src'' }' , String lf to: location / '.project'.
					result := self callToolNamed: 'repository_attach' withArguments: {
							          (#repository -> repositoryName).
							          (#location -> location pathString).
							          (#subdirectory -> 'src').
							          (#packages -> { packageName }) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					result := self exportRepositoryNamed: repositoryName.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					properties := STON fromString: (location / 'src' / '.properties') contents.
					self assert: (properties at: #format) equals: #tonel.
					self assert: (((self dataFrom: result) at: #written) includes: 'src/.properties') ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testGitCommandFailureSignalsStructuredCommandError [

	| error |
	error := self capture: [
			         MCPCommitRepositoryCommand new
				         signalGitCommandFailed: {
						         (#status -> 128).
						         (#output -> 'fatal: no upstream') } asDictionary
				         action: 'commit' ].
	self assert: error errorCode equals: 'commitGitCommandFailed'.
	self assert: error messageText equals: 'fatal: no upstream'.
	self assert: (error details at: #exitStatus) equals: 128.
	self assert: (error details at: #output) equals: 'fatal: no upstream'
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testLineEndingsOfAFileThatMixesThem [
	"A file takes the line ends most of its lines have. Bytes the writer mixes come from a source, and stay."

	| command crlf lf mixed |
	command := MCPRepositoryWorkingCopyCommand new.
	lf := (String lf join: #( 'a' 'b' 'c' 'd' )) utf8Encoded.
	crlf := (String crlf join: #( 'a' 'b' 'c' 'd' )) utf8Encoded.
	mixed := (String streamContents: [ :stream | stream << 'a' << String crlf << 'b' << String crlf << 'c' << String lf << 'd' ])
		         utf8Encoded.
	self assert: (command bytes: lf endingLinesLike: { mixed }) equals: crlf.
	self
		assert: (command bytes: crlf endingLinesLike: {
					 crlf.
					 lf.
					 lf })
		equals: lf.
	self assert: (command bytes: crlf endingLinesLike: #(  )) equals: lf.
	self assert: (command bytes: mixed endingLinesLike: { lf }) equals: mixed
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testLinkedWorktreeAttachExportsOnLinkedBranch [

	| repositoryName packageName initialClassName exportedClassName location linkedLocation branchName createResult exportResult commitResult attachResult searchResult searchData entry exportedClassFile |
	repositoryName := 'MCP Repository Command Linked Worktree Contract Test'.
	packageName := 'MCPToolRepositoryOperationLinkedWorktreePackage'.
	initialClassName := 'MCPToolRepositoryOperationLinkedWorktreeClass'.
	exportedClassName := 'MCPToolRepositoryOperationLinkedWorktreeExportClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestLinkedWorktreeBase'.
	linkedLocation := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestLinkedWorktree'.
	branchName := 'attach-linked-test'.
	exportedClassFile := linkedLocation / 'src' / packageName / (exportedClassName , '.class.st').
	self withExportPackageNamed: packageName className: initialClassName do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					linkedLocation exists ifTrue: [ linkedLocation deleteAll ].
					createResult := self callToolNamed: 'repository_create' withArguments: {
							                (#repository -> repositoryName).
							                (#location -> location pathString).
							                (#subdirectory -> 'src').
							                (#packages -> { packageName }) } asDictionary.
					self deny: (self resultIndicatesError: createResult) description: (self summaryFrom: createResult).
					exportResult := self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: exportResult) description: (self summaryFrom: exportResult).
					commitResult := self callToolNamed: 'repository_commit' withArguments: {
							                (#repository -> repositoryName).
							                (#message -> 'Prepare linked checkout contract test') } asDictionary.
					self deny: (self resultIndicatesError: commitResult) description: (self summaryFrom: commitResult).
					self shellCommand: (String streamContents: [ :stream |
							 stream << 'git -C ' << (self shellQuote: location pathString) << ' remote add origin https://example.com/worktree.git' ]).
					self shellCommand: (String streamContents: [ :stream |
								 stream << 'git -C ' << (self shellQuote: location pathString) << ' worktree add -b ' << branchName << ' '
								 << (self shellQuote: linkedLocation pathString) ]).
					[
						self shellCommand: (String streamContents: [ :stream |
								 stream << 'git -C ' << (self shellQuote: linkedLocation pathString) << ' config branch.' << branchName
								 << '.remote origin' ]).
						self shellCommand: (String streamContents: [ :stream |
									 stream << 'git -C ' << (self shellQuote: linkedLocation pathString) << ' config branch.' << branchName
									 << '.merge refs/heads/' << branchName ]).
						self removeRegisteredRepositoriesNamed: repositoryName.
						attachResult := self callToolNamed: 'repository_attach' withArguments: {
								                (#repository -> repositoryName).
								                (#location -> linkedLocation pathString).
								                (#subdirectory -> 'src').
								                (#packages -> { packageName }) } asDictionary.
						self deny: (self resultIndicatesError: attachResult) description: (self summaryFrom: attachResult).
						searchResult := self searchRepositoriesWith: { (#query -> repositoryName) } asDictionary.
						self deny: (self resultIndicatesError: searchResult) description: (self summaryFrom: searchResult).
						searchData := self dataFrom: searchResult.
						entry := (searchData at: #repositories) anyOne.
						self assert: (entry at: #location) equals: linkedLocation pathString.
						self assert: (entry at: #subdirectory) equals: 'src'.
						self assert: (entry at: #packageCount) equals: 1.
						self createClassNamed: exportedClassName inPackageNamed: packageName.
						exportResult := self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
						self deny: (self resultIndicatesError: exportResult) description: (self summaryFrom: exportResult).
						self assert: exportedClassFile exists ] ensure: [
							self removeClassNamed: exportedClassName.
							self shellCommand: (String streamContents: [ :stream |
										 stream << 'git -C ' << (self shellQuote: location pathString) << ' worktree remove --force '
										 << (self shellQuote: linkedLocation pathString) ]).
							linkedLocation exists ifTrue: [ linkedLocation deleteAll ] ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testOrderOnlyRestoreWritesTheOldFileWhole [
	"A committed file with its methods in another order and one blank line fewer than the writer writes is shorter than what the writer wrote over it. Writing it back must leave nothing of the longer file past its end."

	| class className file location packageName repositoryName |
	repositoryName := 'MCP Export Order Only Shorter Test'.
	packageName := 'MCPToolRepositoryOperationOrderOnlyShorterPackage'.
	className := 'MCPToolRepositoryOperationOrderOnlyShorterClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestExportOrderOnlyShorter'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					class := self classNamed: className.
					class compile: 'alpha ^ 1' classified: 'probing'.
					class compile: 'beta ^ 2' classified: 'probing'.
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					file := location / 'src' / packageName / (className , '.class.st').
					self write: (self tonelSource: file contents withFirstTwoMethodsSwapped: false) to: file.
					self commitAllIn: location message: 'Keep the methods in another order, closer together'.
					self exportRepositoryNamed: repositoryName.
					self git: 'diff --exit-code' in: location ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testPathRuleNamesTheRegisteredPackagesOfAPath [

	| absentPackageName className command location packageName repository repositoryName |
	repositoryName := 'MCP Path Rule Test'.
	packageName := 'MCPToolRepositoryOperationPathRulePackage'.
	absentPackageName := 'MCPToolRepositoryOperationPathRuleAbsentPackage'.
	className := 'MCPToolRepositoryOperationPathRuleClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestPathRule'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self callToolNamed: 'repository_update' withArguments: {
							(#repository -> repositoryName).
							(#addPackages -> { absentPackageName }) } asDictionary.
					self write: 'a' to: location / 'src' / absentPackageName / 'a.st'.
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					command := MCPRepositoryWorkingCopyCommand new.
					{
						('src/{1}/{2}.class.st' format: {
								 packageName.
								 className }).
						('src/{1}' format: { packageName }).
						('src/{1}/' format: { packageName }) } do: [ :path |
						self assert: (command packageNamesForPaths: { path } in: repository) equals: { packageName } ].
					self assert: (command packageNamesForPaths: #( 'src/' ) in: repository) equals: {
							absentPackageName.
							packageName } sort.
					#( 'src/Other/x.st' 'src/Other/' 'README.md' ) do: [ :path |
						self assertEmpty: (command packageNamesForPaths: { path } in: repository) ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadAnswersBranchAndPackages [

	| location packageName repositoryName result |
	repositoryName := 'MCP Reload Answers Test'.
	packageName := 'MCPToolRepositoryOperationReloadAnswersPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReloadAnswers'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationReloadAnswersClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitRepositoryNamed: repositoryName message: 'Hold the package'.
					result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (self summaryFrom: result) equals: ('Reloaded repository {1} from its files, on branch {2}.' format: {
								 repositoryName.
								 (self git: 'symbolic-ref --short HEAD' in: location) }).
					self assert: (self dataFrom: result) keys asArray equals: #( packages ).
					self assert: ((self dataFrom: result) at: #packages) asArray equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadKeepsAClassWithASharedPoolAndASharedVariable [
	"The image lists a class's shared pool before its shared variables, and Tonel reads them the other way round: Monticello's two definitions are equal and hash apart. Reload removes only what the files do not define, so the class stays."

	| className location packageName repositoryName result |
	repositoryName := 'MCP Reload Shared Pool Test'.
	packageName := 'MCPToolRepositoryOperationReloadPoolPackage'.
	className := 'MCPToolRepositoryOperationReloadPoolClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReloadSharedPool'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'class_update' withArguments: {
							(#name -> className).
							(#sharedVariables -> #( 'Shared' )).
							(#sharedPools -> #( 'ChronologyConstants' )) } asDictionary.
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitRepositoryNamed: repositoryName message: 'Hold the package'.
					result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: (self class environment includesKey: className asSymbol).
					self deny: ((self dataFrom: result) includesKey: #removed) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadKeepsTheMethodsOfAClassTheFilesGiveItsFormerName [
	"The methods it loads belong to the class under its new name. The files do not define them there, and yet they are theirs."

	self withClassOfTwoNamesInFilesDo: [ :repositoryName :location |
			| class result |
			class := self classNamed: 'MCPTwoNamesNew'.
			result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
			self deny: ((self dataFrom: result) includesKey: #removed).
			self assert: (class class includesSelector: #probe).
			self assert: (class includesSelector: #probe) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadLeavesTheSenderOfADeprecatedNameAsTheFilesHoldIt [
	"A load runs the class-side initialize of a class it brings. Pharo would rewrite the sender of the deprecated name there, over what the files hold, and the next export would write that. The answer names the deprecation instead."

	| className location packageName repositoryName |
	repositoryName := 'MCP Reload Deprecated Name Test'.
	packageName := 'MCPToolRepositoryOperationReloadDeprecatedPackage'.
	className := 'MCPToolRepositoryOperationReloadDeprecatedClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReloadDeprecated'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationReloadDeprecatedOtherClass' do: [
			[
				| class |
				class := self createClassNamed: className inPackageNamed: packageName.
				self ensureDeprecatedNameFixtureIn: class.
				self ensureMethodSource: 'initialize

	self new sender' protocol: 'class initialization' on: class class.
				self withCleanRepositoryNamed: repositoryName location: location do: [
						| result warnings |
						self
							createRepositoryNamed: repositoryName
							location: location
							subdirectory: 'src'
							packages: { packageName }.
						self exportRepositoryNamed: repositoryName.
						self commitRepositoryNamed: repositoryName message: 'Write the package'.
						self removeClassNamed: className.
						self withSenderRewritingDuring: [
							result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary ].
						self assert: ((self classNamed: className) >> #sender) sourceCode equals: self senderOfDeprecatedNameSource.
						warnings := (self warningsFrom: result) select: [ :each | each includesSubstring: '#sender' ].
						self assert: warnings size equals: 1.
						self assert: (warnings first includesSubstring: 'Use #newName instead.').
						self deny: (warnings first includesSubstring: 'Automatic') ] ] ensure: [ self removeClassNamed: className ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadMarksAPackageWhoseFilesHeadLacks [
	"Reloading files git has not committed leaves the image equal to the files and different from HEAD, which Iceberg marks."

	| className location packageName repository repositoryName result |
	repositoryName := 'MCP Reload Marks Test'.
	packageName := 'MCPToolRepositoryOperationReloadMarksPackage'.
	className := 'MCPToolRepositoryOperationReloadMarksClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReloadMarks'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self commitRepositoryNamed: repositoryName message: 'Write the package'.
					(self classNamed: className) compile: 'probe ^ 1' classified: 'probing'.
					self exportRepositoryNamed: repositoryName.
					result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: ((self classNamed: className) includesSelector: #probe).
					self assert: (repository modifiedPackages collect: [ :each | each name ] as: Array) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadNamesWhatItRemoved [
	"Reload removes what the image holds and the files do not, and names it. A method of a removed class goes with its class, unnamed."

	| className extraClassName location packageName repositoryName result |
	repositoryName := 'MCP Reload Names Removed Test'.
	packageName := 'MCPToolRepositoryOperationReloadRemovedPackage'.
	className := 'MCPToolRepositoryOperationReloadRemovedClass'.
	extraClassName := 'MCPToolRepositoryOperationReloadRemovedExtraClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReloadNamesRemoved'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self
						createRepositoryNamed: repositoryName
						location: location
						subdirectory: 'src'
						packages: { packageName }.
					self exportRepositoryNamed: repositoryName.
					self commitRepositoryNamed: repositoryName message: 'Hold the package'.
					(self classNamed: className) compile: 'probe ^ 1' classified: 'probing'.
					(self classNamed: className) class compile: 'classProbe ^ 2' classified: 'probing'.
					self createClassNamed: extraClassName inPackageNamed: packageName.
					(self classNamed: extraClassName) compile: 'extraProbe ^ 3' classified: 'probing'.
					result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					self assert: ((self summaryFrom: result) endsWith: ' It removed 3 definitions the files do not hold.').
					self assert: ((self dataFrom: result) at: #removed) asArray equals: {
							(className , ' class>>classProbe').
							(className , '>>probe').
							extraClassName }.
					self deny: ((self classNamed: className) includesSelector: #probe).
					self deny: (self class environment includesKey: extraClassName asSymbol) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadRefusesWhenAPackageHasNoSourceOnDisk [

	| location packageDirectory packageName repositoryName result |
	repositoryName := 'MCP Repository Command Reload Missing Source Test'.
	packageName := 'MCPToolRepositoryOperationReloadMissingPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReloadMissing'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationReloadMissingClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self callToolNamed: 'repository_create' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					self callToolNamed: 'repository_export' withArguments: { (#repository -> repositoryName) } asDictionary.
					packageDirectory := (location allChildrenMatching: packageName) detect: [ :each | each isDirectory ] ifNone: [ nil ].
					self deny: packageDirectory isNil description: 'The exported repository should hold the package on disk.'.
					packageDirectory deleteAll.
					result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					self
						assert: (self resultIndicatesError: result)
						description: 'Reloading a package with no source on disk must not report success.'.
					self assert: ((self summaryFrom: result) includesSubstring: 'has no source on disk for ' , packageName) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadSaysItLoadedNothingWhenTheImageHasNoneOfItsPackages [
	"Reload loads only the packages the image has. When the image has none of those the repository registers, it does not answer that it reloaded: it says it loaded nothing, and says of each registered package whether the checkout holds it."

	| className location missingName packageName repositoryName result summary |
	repositoryName := 'MCP Reload Nothing In Image Test'.
	packageName := 'MCPToolRepositoryOperationReloadNothingPackage'.
	missingName := 'MCPToolRepositoryOperationReloadNothingMissingPackage'.
	className := 'MCPToolRepositoryOperationReloadNothingClass'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReloadNothingInImage'.
	self withExportPackageNamed: packageName className: className do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					self commitCheckoutNamed: repositoryName at: location holding: packageName.
					self removeClassNamed: className.
					self removePackageNamed: packageName.
					self attachRepositoryNamed: repositoryName location: location pathString packages: {
							packageName.
							missingName }.
					result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
					summary := self summaryFrom: result.
					self assert: (summary beginsWith:
							 ('None of the packages repository {1} registers is in the image, so reload loaded nothing: it loads only the packages the image has. {2} is in the checkout but not in the image. {3} is in neither the image nor the checkout.'
								  format: {
										  repositoryName.
										  packageName.
										  missingName })).
					self assertEmpty: (self dataFrom: result).
					self deny: (self packageOrganizer hasPackage: packageName) ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testReloadSaysItLoadedNothingWhenTheRepositoryHasNoPackages [
	"A repository that registers no package gives reload nothing to load; registering one is not enough unless the image has it."

	| location repositoryName result |
	repositoryName := 'MCP Reload No Packages Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestReloadNoPackages'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			self attachRepositoryNamed: repositoryName location: location pathString packages: #(  ).
			result := self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary.
			self
				assert: (self summaryFrom: result)
				equals:
					('Repository {1} has no packages, so reload loaded nothing. repository_update addPackages registers them, and reload then loads those the image has.'
						 format: { repositoryName }).
			self assertEmpty: (self dataFrom: result) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testRepositoryToolsAreDiscoverableWithExpectedMetadata [
	"repository_change_list and repository_export are advertised, since they move the image's work to the checkout in every project that has one; the other repository tools are found through tool_search."

	| metadataByName |
	metadataByName := self searchMetadataByToolName.
	#( 'repository_identity_verify' 'repository_create' 'repository_attach' 'repository_update' 'repository_commit'
	   'repository_change_discard' 'repository_reload' 'repository_head_adopt' ) do: [ :toolName |
			| tool |
			tool := self toolRegistry toolNamed: toolName ifAbsent: [ self fail: 'Missing tool ' , toolName ].
			self assert: tool defaultExposure equals: 'discoverable'.
			self assertCollection: (metadataByName at: toolName) keys hasSameElements: #( name description ) ].
	#( 'repository_change_list' 'repository_export' ) do: [ :toolName |
			| tool |
			tool := self toolRegistry toolNamed: toolName ifAbsent: [ self fail: 'Missing tool ' , toolName ].
			self assert: tool defaultExposure equals: 'static'.
			self assert: (self toolRegistry advertisedToolNames includes: toolName).
			self assertCollection: (metadataByName at: toolName) keys hasSameElements: #( name description ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testRepositoryToolsRefuseARegistrationWithoutCheckout [
	"A load from a remote registers its project with no location, and a deleted checkout leaves a location holding nothing. Each tool acting on the repository says it has no checkout, and how to give it one."

	| gone repositoryName |
	repositoryName := 'MCP No Checkout Test'.
	gone := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestNoCheckout'.
	self withCleanRepositoryNamed: repositoryName location: gone do: [
			{
				nil.
				gone } do: [ :registeredLocation |
					| expected repository |
					self removeRegisteredRepositoriesNamed: repositoryName.
					repository := IceLibgitRepository new name: repositoryName.
					registeredLocation ifNotNil: [ repository location: registeredLocation ].
					repository register.
					expected := registeredLocation
						            ifNil: [ 'Repository {1} has no checkout: it is registered with no location.' ]
						            ifNotNil: [ 'Repository {1} has no checkout: nothing is at {2}.' ].
					expected := (expected format: {
							             repositoryName.
							             gone pathString }) , ' repository_attach registers a clone of it under the same name, in its place.'.
					{
						('repository_change_list' -> #(  )).
						('repository_export' -> #(  )).
						('repository_commit' -> { (#message -> 'Commit') }).
						('repository_head_adopt' -> #(  )).
						('repository_change_discard' -> #(  )).
						('repository_reload' -> #(  )).
						('repository_update' -> { (#subdirectory -> 'src') }) } do: [ :call |
							| result |
							result := self callToolNamed: call key withArguments: ({ (#repository -> repositoryName) } , call value) asDictionary.
							self assert: (self resultIndicatesError: result) description: call key.
							self assert: ((self summaryFrom: result) endsWith: expected) description: call key , ': ' , (self summaryFrom: result) ] ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testRepositoryToolsRequiredInputs [

	| expectations |
	expectations := {
		                (MCPToolVerifyRepositoryIdentity -> #( 'repository' )).
		                (MCPToolListRepositoryChanges -> #( 'repository' )).
		                (MCPToolCreateRepository -> #( 'repository' )).
		                (MCPToolAttachRepository -> #( 'repository' 'location' )).
		                (MCPToolUpdateRepository -> #( 'repository' )).
		                (MCPToolExportRepository -> #( 'repository' )).
		                (MCPToolCommitRepository -> #( 'repository' 'message' )).
		                (MCPToolAdoptRepositoryHead -> #( 'repository' )) }.
	expectations do: [ :association | self assert: association key new inputSchema required asArray equals: association value ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testRepositoryToolsUseDedicatedInputs [

	| expectations |
	expectations := {
		                (MCPToolVerifyRepositoryIdentity
		                 -> #( 'repository' 'location' 'branch' 'subdirectory' 'packages' 'modifiedPackages' 'isModified' )).
		                (MCPToolListRepositoryChanges -> #( 'repository' 'location' )).
		                (MCPToolCreateRepository -> #( 'repository' 'location' 'subdirectory' 'packages' )).
		                (MCPToolAttachRepository -> #( 'repository' 'location' 'subdirectory' 'packages' )).
		                (MCPToolUpdateRepository -> #( 'repository' 'location' 'subdirectory' 'addPackages' 'removePackages' )).
		                (MCPToolExportRepository -> #( 'repository' 'location' )).
		                (MCPToolCommitRepository -> #( 'repository' 'location' 'message' )).
		                (MCPToolAdoptRepositoryHead -> #( 'repository' 'location' 'branch' )) }.
	expectations do: [ :association |
			| propertyNames |
			propertyNames := self inputPropertyNamesFor: association key new.
			self assert: propertyNames asArray equals: association value ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testRestoreOrderOnlyTonelChurnRestoresOriginalFile [
	"The snapshot holds each file's bytes by path from the checkout root."

	| command file location original repository restored snapshot |
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestOrderOnly'.
	self deleteDirectoryIfExists: location.
	[
		file := location / 'MCP-Order' / 'MCPOrderTestClass.class.st'.
		original := self tonelClassSourceWithMethods: #( 'alpha' 'beta' ).
		self write: (self tonelClassSourceWithMethods: #( 'beta' 'alpha' )) to: file.
		repository := self newRepositoryNamed: 'MCP Order Only Test' location: location packageNames: #(  ).
		command := MCPRepositoryWorkingCopyCommand new.
		snapshot := Dictionary new.
		snapshot at: 'MCP-Order/MCPOrderTestClass.class.st' put: original utf8Encoded.
		restored := command restoreOrderOnlyTonelChurnFor: repository fromSnapshot: snapshot.
		self assert: restored equals: #( 'MCP-Order/MCPOrderTestClass.class.st' ).
		self assert: file contents equals: original ] ensure: [ self deleteDirectoryIfExists: location ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testSourceFormatChoosesItsOwnReaderAndWriter [

	| command |
	command := MCPRepositoryCommand new.
	self assert: (command sourceRepositoryClassForWriter: IceLibgitTonelWriter) equals: TonelRepository.
	self assert: (command sourceRepositoryClassForWriter: IceLibgitFiletreeWriter) equals: MCFileTreeRepository
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testSourceFormatSupportsEveryFormatIcebergWrites [

	| command icebergFormats |
	command := MCPRepositoryCommand new.
	icebergFormats := (TIceRepositoryWriter users collect: [ :each | each id asString ] as: Array) sort.
	self assert: command supportedSourceFormatIds = icebergFormats description: (String streamContents: [ :stream |
				 stream << 'Every format Iceberg writes must be one this reads back, but it writes ' << icebergFormats printString
				 << ' and this reads ' << command supportedSourceFormatIds printString ]).
	self assert: command supportedSourceFormatIds equals: #( 'filetree' 'tonel' )
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testTonelMethodOrderComparisonIgnoresMethodChunkOrder [

	| command original reordered |
	command := MCPRepositoryWorkingCopyCommand new.
	original := self tonelClassSourceWithMethods: #( 'alpha' 'beta' ).
	reordered := self tonelClassSourceWithMethods: #( 'beta' 'alpha' ).
	self assert: (command tonelMethodOrderEquivalent: original to: reordered)
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testTonelMethodOrderComparisonKeepsSemanticChanges [

	| changed command original |
	command := MCPRepositoryWorkingCopyCommand new.
	original := self tonelClassSourceWithMethods: #( 'alpha' 'beta' ).
	changed := original copyReplaceAll: '^ #beta' with: '^ #changed'.
	self deny: (command tonelMethodOrderEquivalent: original to: changed)
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testUpdateAddsPackageToWorkingCopy [

	| data packageName repository result |
	packageName := 'MCPToolRepositoryOperationAddedPackage'.
	repository := self newRepositoryNamed: 'MCP Repository Command Add Test' location: FileLocator imageDirectory packageNames: #(  ).
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_update' withArguments: {
					          (#repository -> repository name).
					          (#addPackages -> { packageName }) } asDictionary.
			data := self dataFrom: result.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self assert: (self packageNamesIn: repository) equals: { packageName }.
			self assertCollection: data keys hasSameElements: #( addedPackages ).
			self assert: (data at: #addedPackages) equals: { packageName }.
			self assert: (self warningsFrom: result) size equals: 1.
			self assert: ((self warningsFrom: result) first beginsWith: packageName , ' is in neither the image nor the checkout.') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testUpdateGivesAnEmptyCheckoutItsSubdirectory [

	| location repository repositoryName result |
	repositoryName := 'MCP Update Unborn Subdirectory Test'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestUpdateUnbornSubdirectory'.
	self withCleanRepositoryNamed: repositoryName location: location do: [
			location ensureCreateDirectory.
			self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
			result := self callToolNamed: 'repository_attach' withArguments: {
					          (#repository -> repositoryName).
					          (#location -> location pathString) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			result := self callToolNamed: 'repository_update' withArguments: {
					          (#repository -> repositoryName).
					          (#subdirectory -> 'src') } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
			self assert: repository subdirectory equals: 'src'.
			self assert: ((self summaryFrom: result) includesSubstring: '.project') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testUpdateKeepsThePackagesOfACheckoutItGivesASubdirectory [

	| location packageName repository repositoryName result |
	repositoryName := 'MCP Update Keeps Packages Test'.
	packageName := 'MCPToolRepositoryOperationKeptPackage'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestUpdateKeepsPackages'.
	self withExportPackageNamed: packageName className: 'MCPToolRepositoryOperationKeptClass' do: [
			self withCleanRepositoryNamed: repositoryName location: location do: [
					location ensureCreateDirectory.
					self shellCommand: 'git init --initial-branch=main ' , (self shellQuote: location pathString).
					self callToolNamed: 'repository_attach' withArguments: {
							(#repository -> repositoryName).
							(#location -> location pathString).
							(#packages -> { packageName }) } asDictionary.
					result := self callToolNamed: 'repository_update' withArguments: {
							          (#repository -> repositoryName).
							          (#subdirectory -> 'src') } asDictionary.
					self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
					repository := IceRepository repositories detect: [ :each | each name asString = repositoryName ].
					self assert: (self packageNamesIn: repository) equals: { packageName } ] ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testUpdateRemovesPackageWithoutUnloading [

	| data packageName repository result |
	packageName := 'MCPToolRepositoryOperationRemovalPackage'.
	self withoutEpiceaDuring: [ self packageOrganizer ensurePackage: packageName ].
	[
		repository := self
			              newRepositoryNamed: 'MCP Repository Command Remove Test'
			              location: FileLocator imageDirectory
			              packageNames: { packageName }.
		self withRegisteredRepository: repository do: [
				result := self callToolNamed: 'repository_update' withArguments: {
						          (#repository -> repository name).
						          (#removePackages -> { packageName }) } asDictionary.
				data := self dataFrom: result.
				self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
				self assert: (self packageNamesIn: repository) equals: #(  ).
				self assert: (self packageOrganizer hasPackage: packageName).
				self assertCollection: data keys hasSameElements: #( removedPackages ).
				self assert: (data at: #removedPackages) equals: { packageName } ] ] ensure: [ self removePackageNamed: packageName ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testUpdateWithNothingToDoNamesItsArguments [

	| repository result |
	repository := self
		              newRepositoryNamed: 'MCP Repository Command Nothing To Do Test'
		              location: FileLocator imageDirectory
		              packageNames: #(  ).
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_update' withArguments: { (#repository -> repository name) } asDictionary.
			self assert: (self resultIndicatesError: result).
			self assert: ((self errorFrom: result) at: #errorCode) equals: 'NoRepositoryUpdateRequested'.
			self
				assert: (self summaryFrom: result)
				equals: 'repository_update needs at least one of subdirectory, addPackages or removePackages.' ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testVerifyIdentityPassesWhenExpectedIdentityMatches [

	| repository result |
	repository := self newTestRepositoryNamed: 'MCP VerifyIdentity Match Test Repository'.
	repository workingCopy packageNames: #( 'MCP-Tests' 'MCP' ).
	repository modifiedPackageNames: #( 'MCP' ).
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_identity_verify' withArguments: {
					          (#repository -> repository name).
					          (#location -> repository location pathString).
					          (#branch -> 'main').
					          (#subdirectory -> '').
					          (#packages -> #( 'MCP' 'MCP-Tests' )).
					          (#modifiedPackages -> #( 'MCP' )).
					          (#isModified -> true) } asDictionary.
			self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
			self
				assert: (self summaryFrom: result)
				equals:
				'Verified repository MCP VerifyIdentity Match Test Repository: location, branch, subdirectory, packages, modifiedPackages, isModified as expected.'.
			self assertEmpty: (self dataFrom: result).
			self assert: repository actionLog asArray equals: #(  ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testVerifyIdentityReadsItsMismatchesWithoutStructuredContent [

	| contentText repository result |
	repository := self newTestRepositoryNamed: 'MCP VerifyIdentity Content Test Repository'.
	repository workingCopy packageNames: #( 'MCP' ).
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_identity_verify' withArguments: {
					          (#repository -> repository name).
					          (#branch -> 'feature').
					          (#packages -> #( 'MCP' 'MCP-Tests' )) } asDictionary.
			self assert: (self resultIndicatesError: result).
			contentText := (result at: #content) first at: #text.
			self assert: (contentText includesSubstring: 'Repository identity verification failed').
			self assert: (contentText includesSubstring: 'branch: expected feature, actual main').
			self assert: (contentText includesSubstring: 'packages: expected [MCP, MCP-Tests], actual [MCP]') ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testVerifyIdentityReportsStructuredMismatch [

	| branchMismatch errorDetails mismatchFields repository result |
	repository := self newTestRepositoryNamed: 'MCP VerifyIdentity Mismatch Test Repository'.
	repository workingCopy packageNames: #( 'MCP' ).
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_identity_verify' withArguments: {
					          (#repository -> repository name).
					          (#branch -> 'feature').
					          (#packages -> #( 'MCP' 'MCP-Tests' )).
					          (#isModified -> true) } asDictionary.
			self assert: (self resultIndicatesError: result).
			self assert: ((self summaryFrom: result) includesSubstring: 'Repository identity verification failed').
			errorDetails := self errorFrom: result.
			self assert: (errorDetails at: #errorCode) equals: 'RepositoryIdentityMismatch'.
			self assert: (errorDetails at: #action) equals: 'verifyIdentity'.
			mismatchFields := (errorDetails at: #mismatches) collect: [ :each | each at: #field ].
			self assert: mismatchFields asArray sort equals: #( 'branch' 'isModified' 'packages' ).
			branchMismatch := (errorDetails at: #mismatches) detect: [ :each | (each at: #field) = 'branch' ].
			self assert: (branchMismatch at: #expected) equals: 'feature'.
			self assert: (branchMismatch at: #actual) equals: 'main'.
			self assert: repository actionLog asArray equals: #(  ) ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testVerifyIdentityReportsWrongLocationAsIdentityMismatch [

	| errorDetails locationMismatch repository result |
	repository := self newTestRepositoryNamed: 'MCP VerifyIdentity Location Mismatch Test Repository'.
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_identity_verify' withArguments: {
					          (#repository -> repository name).
					          (#location -> 'memory://different-location') } asDictionary.
			self assert: (self resultIndicatesError: result).
			errorDetails := self errorFrom: result.
			self assert: (errorDetails at: #errorCode) equals: 'RepositoryIdentityMismatch'.
			locationMismatch := (errorDetails at: #mismatches) detect: [ :each | (each at: #field) = 'location' ].
			self assert: (locationMismatch at: #expected) equals: 'memory://different-location'.
			self assert: (locationMismatch at: #actual) equals: repository location pathString ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> testVerifyIdentityRequiresExpectedIdentityField [

	| errorDetails repository result |
	repository := self newTestRepositoryNamed: 'MCP VerifyIdentity Missing Expected Field Test Repository'.
	self withRegisteredRepository: repository do: [
			result := self callToolNamed: 'repository_identity_verify' withArguments: { (#repository -> repository name) } asDictionary.
			self assert: (self resultIndicatesError: result).
			errorDetails := self errorFrom: result.
			self assert: (errorDetails at: #errorCode) equals: 'RepositoryIdentityExpectationRequired'.
			self assert: ((self summaryFrom: result) includesSubstring: 'requires at least one expected identity field') ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> tonel3ClassFileOf: aClassName in: aPackageName [
	"The class file Pharo 12 and later write for testExportKeepsTheTonel3TheCheckoutHolds's class."

	^ String streamContents: [ :stream |
			  stream
				  << '"';
				  lf.
			  stream
				  << 'A probe whose comment holds a ""definition"":';
				  lf.
			  stream
				  << 'Class {';
				  lf.
			  stream
				  << '}';
				  lf.
			  stream
				  << '"';
				  lf.
			  stream
				  << 'Class {';
				  lf;
				  tab.
			  (stream << '#name : ''' << aClassName)
				  << ''',';
				  lf;
				  tab.
			  stream
				  << '#superclass : ''Object'',';
				  lf;
				  tab.
			  (stream << '#category : ''' << aPackageName)
				  << '-Generated'',';
				  lf;
				  tab.
			  (stream << '#package : ''' << aPackageName)
				  << ''',';
				  lf;
				  tab.
			  stream
				  << '#tag : ''Generated''';
				  lf.
			  stream
				  << '}';
				  lf.
			  { ' class >> classProbe'. ' >> probe' } with: #( 2 1 ) do: [ :header :answer |
					  stream lf.
					  stream
						  << '{ #category : ''probing'' }';
						  lf.
					  (stream << aClassName << header)
						  << ' [';
						  lf;
						  lf;
						  tab.
					  stream
						  << '^ ';
						  print: answer;
						  lf.
					  stream
						  << ']';
						  lf ] ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> tonel3FilesOfClassNamed: aClassName inPackageNamed: aPackageName [
	"The files Pharo 12 and later write for testExportKeepsTheTonel3TheCheckoutHolds's package, by name."

	| extension |
	extension := String streamContents: [ :stream |
			             (stream << 'Extension { #name : ''' << self class name)
				             << ''' }';
				             lf.
			             #( #tonel3ProbeA #a #tonel3ProbeB #b ) pairsDo: [ :selector :answer |
					             stream lf.
					             (stream << '{ #category : ''*' << aPackageName)
						             << ''' }';
						             lf.
					             (stream << self class name << ' >> ' << selector)
						             << ' [';
						             lf;
						             lf;
						             tab.
					             (stream << '^ #')
						             << answer;
						             lf.
					             stream
						             << ']';
						             lf ] ].
	^ Dictionary new
		  at: aClassName , '.class.st' put: (self tonel3ClassFileOf: aClassName in: aPackageName);
		  at: self class name asString , '.extension.st' put: extension;
		  at: 'package.st' put: (String streamContents: [ :stream |
						   (stream << 'Package { #name : ''' << aPackageName)
							   << ''' }';
							   lf ]);
		  yourself
]

{ #category : 'private - fixtures' }
MCPToolRepositoryOperationTest >> tonelClassSourceWithMethods: methodSelectors [

	| stream |
	stream := WriteStream on: String new.
	stream
		nextPutAll: '"Order-only Tonel fixture"';
		nextPut: Character lf;
		nextPutAll: 'Class {';
		nextPut: Character lf;
		nextPutAll: String tab , '#name : ''MCPOrderTestClass'',';
		nextPut: Character lf;
		nextPutAll: String tab , '#superclass : ''Object'',';
		nextPut: Character lf;
		nextPutAll: String tab , '#category : ''MCP-Order''';
		nextPut: Character lf;
		nextPutAll: '}';
		nextPut: Character lf.
	methodSelectors do: [ :selector |
			stream
				nextPut: Character lf;
				nextPutAll: '{ #category : ''tests'' }';
				nextPut: Character lf;
				nextPutAll: 'MCPOrderTestClass >> ' , selector;
				nextPut: Character lf;
				nextPutAll: '[';
				nextPut: Character lf;
				nextPutAll: (String streamContents: [ :stream | stream << String tab << '^ #' << selector ]);
				nextPut: Character lf;
				nextPutAll: ']';
				nextPut: Character lf ].
	^ stream contents
]

{ #category : 'private - fixtures' }
MCPToolRepositoryOperationTest >> tonelSource: aString withFirstTwoMethodsSwapped: keepsBlankLine [
	"The Tonel source with its first two methods in the other order, which the writer would put back. Without the blank line, the source also has one blank line fewer between them than the writer writes."

	| first second |
	first := aString findString: '{ #category'.
	second := aString findString: '{ #category' startingAt: first + 1.
	^ String streamContents: [ :stream |
			  stream << (aString copyFrom: 1 to: first - 1) << (aString copyFrom: second to: aString size).
			  keepsBlankLine ifTrue: [ stream nextPut: Character lf ].
			  stream << (aString copyFrom: first to: second - 2) ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> uncommittedPathsIn: aLocation [
	"The paths git itself names, run outside the tools under test, with quotes around those that hold a space."

	^ ((MCPShell current resultOf: (String streamContents: [ :stream |
				     stream << 'git -C ' << (self shellQuote: aLocation pathString)
				     << ' -c core.quotePath=false status --porcelain --untracked-files=all' ])) at: #output) lines collect: [ :each |
		  (each allButFirst: 3) copyWithout: $" ]
]

{ #category : 'tests' }
MCPToolRepositoryOperationTest >> updateRepositoryNamed: aRepositoryName subdirectory: aSubdirectory addPackages: packageNames [

	| result |
	result := self callToolNamed: 'repository_update' withArguments: {
			          (#repository -> aRepositoryName).
			          (#subdirectory -> aSubdirectory).
			          (#addPackages -> packageNames) } asDictionary.
	self deny: (self resultIndicatesError: result) description: (self summaryFrom: result)
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> withCheckoutOfTwoVersionsOfProject: aProjectName do: aBlock [
	"A checkout repository_create made of a project that holds its baseline alone, with two commits: the first, tagged v1, holds the baseline without the method version that the second gives it. aBlock takes its location."

	| baselineName location result |
	baselineName := 'BaselineOf' , aProjectName.
	location := self temporaryRepositoryLocationNamed: aProjectName.
	[
		self withExportPackageNamed: baselineName className: baselineName do: [
				self withCleanRepositoryNamed: aProjectName location: location do: [
						self callToolNamed: 'class_update' withArguments: {
								(#name -> baselineName).
								(#superclass -> 'BaselineOf') } asDictionary.
						(self classNamed: baselineName) compile: 'baseline: spec <baseline> spec for: #common do: [ ]' classified: 'baselines'.
						self
							createRepositoryNamed: aProjectName
							location: location
							subdirectory: 'src'
							packages: { baselineName }.
						self git: ('remote add origin https://github.com/mcp-tests/{1}.git' format: { aProjectName }) in: location.
						result := self commitRepositoryNamed: aProjectName message: 'First'.
						self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
						self git: 'tag v1' in: location.
						(self classNamed: baselineName) compile: 'version ^ 2' classified: 'accessing'.
						self write: 'committed' to: location / 'notes.txt'.
						result := self commitRepositoryNamed: aProjectName message: 'Second'.
						self deny: (self resultIndicatesError: result) description: (self summaryFrom: result).
						aBlock value: location ] ] ] ensure: [
			Metacello registry
				baseline: aProjectName;
				unregister ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> withClassOfTwoNamesInFilesDo: aBlock [
	"Evaluate aBlock with the name and the location of a repository whose files extend a class by its former name, as those of a project do that is older than the name. The image knows the class by both, and holds what the files do."

	| className formerName location packageName repositoryName |
	repositoryName := 'MCP Two Names Test'.
	packageName := 'MCPTwoNamesPackage'.
	className := 'MCPTwoNamesNew'.
	formerName := 'MCPTwoNamesOld'.
	location := self temporaryRepositoryLocationNamed: 'MCPToolRepositoryOperationTestTwoNames'.
	self withExportPackageNamed: packageName className: 'MCPTwoNamesOther' do: [
			self withExportPackageNamed: 'MCPTwoNamesClassPackage' className: className do: [
					self withCleanRepositoryNamed: repositoryName location: location do: [
							| extension former |
							(self classNamed: className) class compile: 'probe ^ 1' classified: '*' , packageName.
							(self classNamed: className) compile: 'probe ^ 2' classified: '*' , packageName.
							self
								createRepositoryNamed: repositoryName
								location: location
								subdirectory: 'src'
								packages: { packageName }.
							self exportRepositoryNamed: repositoryName.
							extension := location / 'src' / packageName / (className , '.extension.st').
							former := extension contents copyReplaceAll: className with: formerName.
							extension delete.
							self write: former to: extension parent / (formerName , '.extension.st').
							self commitAllIn: location message: 'Hold files older than the name'.
							[
								self class environment at: formerName asSymbol put: (self classNamed: className).
								self deny: (self resultIndicatesError:
										 (self callToolNamed: 'repository_reload' withArguments: { (#repository -> repositoryName) } asDictionary)).
								aBlock value: repositoryName value: location ] ensure: [ self class environment removeKey: formerName asSymbol ] ] ] ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> withCleanRepositoryNamed: aRepositoryName location: aFileReference do: aBlock [

	[
		self removeRegisteredRepositoriesNamed: aRepositoryName.
		self deleteDirectoryIfExists: aFileReference.
		aBlock value ] ensure: [
			self removeRegisteredRepositoriesNamed: aRepositoryName.
			self deleteDirectoryIfExists: aFileReference ]
]

{ #category : 'private - line endings' }
MCPToolRepositoryOperationTest >> withCommittedCheckoutEndingLinesWith: aLineEnding do: aBlock [
	"A checkout of two packages, each with one class of two methods, committed with git in files that all end their lines with aLineEnding, and which git compares byte for byte. Its name and its location hold a space, a quote and an accent. aBlock takes its name and its location; MCPLineEndsAlpha is the class of the first package, MCPLineEndsBeta of the second."

	| location repositoryName |
	repositoryName := 'MCP l''été'.
	location := self temporaryRepositoryLocationNamed: repositoryName.
	self withExportPackageNamed: 'MCPLineEnds-A' className: 'MCPLineEndsAlpha' do: [
			self withExportPackageNamed: 'MCPLineEnds-B' className: 'MCPLineEndsBeta' do: [
					self withCleanRepositoryNamed: repositoryName location: location do: [
							#( 'MCPLineEndsAlpha' 'MCPLineEndsBeta' ) do: [ :each |
									self compile: 'one' answering: '1' in: each.
									self compile: 'two' answering: '2' in: each ].
							self
								createRepositoryNamed: repositoryName
								location: location
								subdirectory: 'src'
								packages: #( 'MCPLineEnds-A' 'MCPLineEnds-B' ).
							self exportRepositoryNamed: repositoryName.
							(self filePathsIn: location) do: [ :each | self endLinesOf: (location resolveString: each) with: aLineEnding ].
							self git: 'config core.autocrlf false' in: location.
							self commitAllIn: location message: 'Two packages'.
							self adoptHeadOf: repositoryName.
							aBlock value: repositoryName value: location ] ] ]
]

{ #category : 'private - classes' }
MCPToolRepositoryOperationTest >> withExportPackageNamed: aPackageName className: aClassName do: aBlock [

	[
		self removeClassNamed: aClassName.
		self removePackageNamed: aPackageName.
		self createClassNamed: aClassName inPackageNamed: aPackageName.
		aBlock value ] ensure: [
			self removeClassNamed: aClassName.
			self removePackageNamed: aPackageName ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> withRegisteredRepository: aRepository do: aBlock [

	| registry |
	registry := IceRepository registry.
	registry add: aRepository.
	[ aBlock value ] ensure: [
			registry remove: aRepository ifAbsent: [ ].
			self deleteTemporaryMetadataRepositoryFor: aRepository ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> withTwoSourceDirectoriesIn: aFileReference repositoryNamed: aRepositoryName do: aBlock [
	"A registered checkout whose commit holds a package in interop/src and another in src, the source directory its .project names."

	| corePackageName interopPackageName |
	corePackageName := 'MCPToolRepositoryOperationCore'.
	interopPackageName := 'MCPToolRepositoryOperationInterop'.
	self withExportPackageNamed: corePackageName className: 'MCPToolRepositoryOperationCoreClass' do: [
			self withExportPackageNamed: interopPackageName className: 'MCPToolRepositoryOperationInteropClass' do: [
					self withCleanRepositoryNamed: aRepositoryName location: aFileReference do: [
							self
								createRepositoryNamed: aRepositoryName
								location: aFileReference
								subdirectory: 'interop/src'
								packages: { interopPackageName }.
							self callToolNamed: 'repository_export' withArguments: { (#repository -> aRepositoryName) } asDictionary.
							self callToolNamed: 'repository_update' withArguments: {
									(#repository -> aRepositoryName).
									(#subdirectory -> 'src').
									(#addPackages -> { corePackageName }).
									(#removePackages -> { interopPackageName }) } asDictionary.
							self callToolNamed: 'repository_export' withArguments: { (#repository -> aRepositoryName) } asDictionary.
							self commitAllIn: aFileReference message: 'Two source directories'.
							aBlock value ] ] ]
]

{ #category : 'private' }
MCPToolRepositoryOperationTest >> write: aString to: aFileReference [

	aFileReference parent ensureCreateDirectory.
	aFileReference ensureDelete.
	aFileReference writeStreamDo: [ :stream | stream nextPutAll: aString ]
]
