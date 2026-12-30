"
Runs test selections until a deadline: the operation behind test_run.

Every selection is resolved and checked before any test runs. Each test then runs into a result of its own, so that it counts once, until the deadline stops one, and what is left is listed as selections to run next. It answers an MCPRunTestsResult.

A test or a tearDown that the deadline finds in a call to a library is stopped when that call returns. When it does not return in time, the answer is given without it: the call leaves the process that runs the tests, which stops the test and tears down the resources once the library lets it go.

"
Class {
	#name : 'MCPRunTestsCommand',
	#superclass : 'MCPCommand',
	#instVars : [
		'selections',
		'timeoutMilliseconds',
		'resources',
		'warnings',
		'suites',
		'resultSoFar',
		'heldAnswer',
		'leave'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'accessing' }
MCPRunTestsCommand class >> processName [
	"What the process the tests run in is called: the tool's name, which a person listing processes recognises."

	^ 'test_run'
]

{ #category : 'instance creation' }
MCPRunTestsCommand class >> selections: someSelections timeoutMilliseconds: anInteger [
	"Runs the selections until the deadline."

	^ self new initializeSelections: someSelections timeoutMilliseconds: anInteger
]

{ #category : 'private - not run' }
MCPRunTestsCommand >> addNotRunStartingAt: startIndex to: notRun [
	"The selections from startIndex on, after the one a timeout fell in, each whole when none of its cases was lost to an earlier selection, else its cases as methods. Answers how many tests they hold."

	| count |
	count := 0.
	startIndex to: selections size do: [ :index |
			| selection testCases uniqueTestCases |
			selection := selections at: index.
			testCases := self testCasesFor: selection.
			uniqueTestCases := suites takeNewAmong: testCases.
			count := count + uniqueTestCases size.
			uniqueTestCases ifNotEmpty: [
					notRun addAll: (uniqueTestCases size = testCases size
							 ifTrue: [ { selection } ]
							 ifFalse: [ self methodSelectionsForTestCases: uniqueTestCases ]) ] ].
	^ count
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> deadlineForTimeoutMilliseconds: milliseconds [

	^ Time millisecondClockValue + milliseconds
]

{ #category : 'executing' }
MCPRunTestsCommand >> execute [
	"The result, with a warning that names the code the tests changed and left so."

	| changes result |
	changes := MCPChangesLeftBehind new.
	result := changes recordDuring: [ self runTests ].
	warnings addAll: changes warnings.
	^ result
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> hasTimedOutAt: deadline [

	^ (self millisecondsRemainingUntil: deadline) <= 0
]

{ #category : 'private - held' }
MCPRunTestsCommand >> heldLocationIn: aProcess of: aTestCase [
	"Where the test held in aProcess calls the library: the first context below those of Pharo's own way of calling one, unless that is the test method."

	| context |
	context := aProcess suspendedContext.
	[ context isNotNil and: [ self isLibraryCallContext: context ] ] whileTrue: [ context := context sender ].
	^ context ifNotNil: [ self locationOf: context in: aTestCase ]
]

{ #category : 'initialization' }
MCPRunTestsCommand >> initialize [

	super initialize.
	resources := OrderedCollection new.
	warnings := OrderedCollection new.
	suites := MCPTestSuites new
]

{ #category : 'initialization' }
MCPRunTestsCommand >> initializeSelections: someSelections timeoutMilliseconds: anInteger [

	selections := someSelections.
	timeoutMilliseconds := anInteger
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> interruptedTearDownTimeLimit [
	"How long the test a timeout interrupts has for its tearDown, after which a tearDown that hangs is stopped. An interrupted tearDown of a resource has as long for what it still runs."

	^ 1 second
]

{ #category : 'private - held' }
MCPRunTestsCommand >> isLeft [
	"Whether the call answers without the process that runs the tests."

	^ heldAnswer isNotNil
]

{ #category : 'private - held' }
MCPRunTestsCommand >> isLibraryCallContext: aContext [
	"Whether aContext belongs to Pharo's own way of calling a library, the ensure: that it runs a call in included."

	| package |
	aContext receiver isBlock ifTrue: [ ^ true ].
	package := aContext compiledCode method package ifNil: [ ^ false ].
	^ #( 'ThreadedFFI' 'UnifiedFFI' ) anySatisfy: [ :each | package name beginsWith: each ]
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> isTestSelector: aSelector in: aTestClass [
	"Whether a test_run selection that names aSelector in aTestClass runs it as a test: the class answers it, and the class's suite holds a case of it. A class that uses a trait can leave out the trait's test, and a trait's helper is no test anywhere."

	^ (aTestClass lookupSelector: aSelector) isNotNil and: [
		  (suites casesOf: aTestClass) anySatisfy: [ :each | each selector == aSelector ] ]
]

{ #category : 'private - held' }
MCPRunTestsCommand >> leaveAnswering: aBlock [
	"The process that runs the tests cannot be stopped now, so the call answers what aBlock does, and leaves that process to end by itself. It runs in the process of a time limit, above the tests, so it only notes aBlock."

	self isLeft ifTrue: [ ^ self ].
	heldAnswer := aBlock.
	leave value
]

{ #category : 'private - held' }
MCPRunTestsCommand >> leaveTest: aTestCase heldIn: aProcess [

	| location |
	location := self heldLocationIn: aProcess of: aTestCase.
	self leaveAnswering: [ self resultWith: (MCPTestOutcome held: aTestCase location: location) ]
]

{ #category : 'private - held' }
MCPRunTestsCommand >> libraryCallTimeLimit [
	"How long a call to a library has to return after the time given to what made it, before the call answers without it. Most calls that take long, such as the clone of a repository, return in that time."

	^ 5 seconds
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> liftTimeLimitOf: aTestCase [
	"The deadline watches the test it interrupts until that ends. SUnit's own limit would stop it in a call that the thread of a worker runs too, so it no longer applies. A deadline that falls outside the test's managed run has no such limit to lift."

	aTestCase executionEnvironment isTest ifTrue: [ aTestCase timeLimit: 1 day ]
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> locationOf: aContext in: aTestCase [
	"Where the test was running when the timeout fell, unless that was the test method."

	^ MCPStructuredTestResult locationOf: aContext in: aTestCase
]

{ #category : 'private - not run' }
MCPRunTestsCommand >> methodSelectionsForTestCases: someTestCases [
	"One selection each, in order, so that the cases of a parameterized test name their method once."

	| names |
	names := Set new.
	^ Array streamContents: [ :stream |
			  someTestCases do: [ :each |
					  | selection |
					  selection := self selectionForTestCase: each.
					  (names includes: selection displayName) ifFalse: [
							  names add: selection displayName.
							  stream nextPut: selection ] ] ]
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> millisecondsRemainingUntil: deadline [

	^ 0 max: deadline - Time millisecondClockValue
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> notATestClassReasonOn: aStream for: aClass selection: aSelection [
	"After the words that name aClass, what it is instead of a test class, and what to do: a trait's tests run in the test classes that use it, a class becomes a test class once it subclasses TestCase, which class_update changes, and a class with no superclass is left at that."

	aClass isTrait ifTrue: [ ^ self traitTestClassesOn: aStream for: aClass selection: aSelection ].
	aClass superclass ifNil: [ ^ aStream nextPutAll: ' has no superclass, and a test class subclasses TestCase.' ].
	aStream nextPutAll: ' is a subclass of '.
	self testCaseSuperclassAdviceOn: aStream for: aClass
]

{ #category : 'private - not run' }
MCPRunTestsCommand >> notRunSelectionsFor: aSelection testCases: testCases uniqueTestCases: uniqueTestCases startingAt: startIndex [
	"What is left of the selection a timeout fell in, as test_run arguments: the selection itself when none of its cases ran or was lost to an earlier selection; else, for a package, each class from the interrupted one on, whole when none of its cases ran or was lost, else its cases left as methods; for a class or a method, its cases left as methods."

	| left |
	(startIndex = 1 and: [ uniqueTestCases size = testCases size ]) ifTrue: [ ^ { aSelection } ].
	left := uniqueTestCases allButFirst: startIndex - 1.
	aSelection isPackageSelection ifFalse: [ ^ self methodSelectionsForTestCases: left ].
	^ Array streamContents: [ :stream |
			  (self testCasesByClassIn: left) do: [ :each |
					  (testCases count: [ :testCase | (suites suiteClassOf: testCase) == each key ]) = each value size
						  ifTrue: [ stream nextPut: (MCPTestSelectionSpec className: each key name asString) ]
						  ifFalse: [ stream nextPutAll: (self methodSelectionsForTestCases: each value) ] ] ]
]

{ #category : 'private' }
MCPRunTestsCommand >> notingSelectionsWithoutTests: aResult [
	"The selections that hold no test are said whatever the deadline, since running cannot change that."

	^ aResult
		  withoutTests: (selections select: [ :each | (self testCasesFor: each) isEmpty ]);
		  yourself
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> refusalOf: aSelection [
	"Nil for a selection that holds tests, or a package; else its sentence and its entry. A test class whose suite holds no case of the method is refused, and so is any class that is not a test class, saying what it is instead."

	| entry selectionText testClass |
	aSelection isPackageSelection ifTrue: [ ^ nil ].
	testClass := aSelection testClass.
	selectionText := aSelection resolvedName.
	entry := Dictionary new.
	entry at: #selection put: selectionText.
	entry at: #class put: testClass name asString.
	testClass isTestCase ifFalse: [
			^ (String streamContents: [ :stream |
					   aSelection hasTestMethod
						   ifTrue: [ stream << selectionText << ' is not a test: ' << testClass name ]
						   ifFalse: [ stream << testClass name << ' is not a test class: it' ].
					   self notATestClassReasonOn: stream for: testClass selection: aSelection ]) -> entry ].
	aSelection hasTestMethod ifFalse: [ ^ nil ].
	(self testCasesFor: aSelection) ifNotEmpty: [ ^ nil ].
	^ (self textForMethod: selectionText notATestOf: testClass name) -> entry
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> refuseSelectionsThatAreNotTests [
	"One sentence per selection that is no test, in selection order, all in one refusal."

	| refusals |
	refusals := (selections collect: [ :each | self refusalOf: each ]) reject: [ :each | each isNil ].
	refusals ifEmpty: [ ^ self ].
	MCPCommandError
		signalErrorCode: ((selections anySatisfy: [ :each | each isPackageSelection not and: [ each testClass isTestCase not ] ])
				 ifTrue: [ #NotATestClass ]
				 ifFalse: [ #NotATest ])
		message: (' ' join: (refusals collect: [ :each | each key ]))
		details: { (#notTests -> (refusals collect: [ :each | each value ] as: Array)) } asDictionary
]

{ #category : 'private' }
MCPRunTestsCommand >> resetResource: aResource until: deadline [
	"Tear the resource down in what is left until the deadline, or in resourceTearDownTimeLimit when less is left. The tests ran whatever a tearDown does, so what goes wrong in it, a failed assertion as much as an error, is a warning. SUnit forgets the resource however its tearDown ends, so the next run sets up its own."

	| milliseconds |
	milliseconds := (self millisecondsRemainingUntil: deadline) max: self resourceTearDownTimeLimit asMilliSeconds.
	[
		self resumingEveryNotificationDuring: [
				(self timeLimitOf: milliseconds)
					value: [ aResource reset ]
					onTimeout: [
							warnings add: ('Tearing down test resource {1} was stopped after {2} ms.' format: {
										 aResource name.
										 milliseconds }) ]
					onHeld: [
							warnings add:
								('Tearing down test resource {1} could not be stopped after {2} ms: a call to a library holds it, or it is suspended. It is stopped once it goes on.'
									 format: {
											 aResource name.
											 milliseconds }).
							self leaveAnswering: [ self resultWith: nil ] ] ] ]
		on: Exception
		do: [ :exception |
				warnings add: ('Tearing down test resource {1} failed: {2}.' format: {
							 aResource name.
							 exception mcpMessageText }) ]
]

{ #category : 'private' }
MCPRunTestsCommand >> resetResourcesUntil: deadline [
	"Tear down the resources of the tests that ran, as SUnit does at the end of a suite, each before those it needs. Each test runs without its suite here, and SUnit keeps a resource until something resets it. Each is reset by itself, so that one that fails leaves none of the others for the next run."

	| available |
	available := OrderedCollection new.
	resources do: [ :each | each resetOrAddResourcesTo: available ].
	available reverseDo: [ :each | self resetResource: each until: deadline ]
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> resolve: aSelection [
	"Looks up what aSelection names, refusing it in the lookup's words when it names nothing. A method is looked up as its class answers it, so a test the class inherits is found."

	| testClass |
	aSelection isPackageSelection ifTrue: [ ^ MCPImageLookup packageNamed: aSelection packageName ].
	testClass := aSelection testClass.
	aSelection testMethodName ifNotNil: [ :selector |
		(testClass lookupSelector: selector asSymbol) ifNil: [ MCPCommandError signalMissingMethod: selector in: testClass ] ]
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> resourceTearDownTimeLimit [
	"How long a resource has for its tearDown when the deadline leaves it less. A resource can hold what is outside the image, such as a server, so it gets longer than the tearDown of an interrupted test."

	^ 5 seconds
]

{ #category : 'private' }
MCPRunTestsCommand >> resultAfter: someOutcomes stoppedBy: anOutcome at: anIndex testCases: testCases uniqueTestCases: uniqueTestCases ran: aCount [
	"The result when anOutcome, of a test that did not finish, ends the run after aCount tests of the selection at anIndex: what is left of that selection and of the later ones is listed to run next."

	| notRun notRunCount |
	notRun := OrderedCollection withAll: (self
			           notRunSelectionsFor: (selections at: anIndex)
			           testCases: testCases
			           uniqueTestCases: uniqueTestCases
			           startingAt: aCount + 1).
	notRunCount := uniqueTestCases size - aCount + (self addNotRunStartingAt: anIndex + 1 to: notRun).
	^ self
		  timedOutResultFor: someOutcomes
		  interruption: (anOutcome isInterrupted ifTrue: [ anOutcome ])
		  notRun: notRun
		  notRunCount: notRunCount
]

{ #category : 'private - held' }
MCPRunTestsCommand >> resultWith: anOutcomeOrNil [
	"The result as it stands: what ran by now, with the test that was held, or, when a test resource was, the whole of it."

	^ self notingSelectionsWithoutTests: (resultSoFar value: anOutcomeOrNil)
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> resumingNotificationsOf: aTestCase into: aResult during: aBlock [
	"While a notification is resumed, what its process signals passes over the handlers further in, SUnit's own among them. A time limit of the test that falls then is recorded here, or it would end the whole run."

	^ [ self resumingEveryNotificationDuring: aBlock ]
		  on: TestTookTooMuchTime
		  do: [ :late | aResult record: late forTestCase: aTestCase ]
]

{ #category : 'private' }
MCPRunTestsCommand >> runEachSelectionUntil: deadline [
	"Runs the selections in order until the deadline. The first test it stops ends the run, and what is left of its selection and of the later ones is listed to run next. The answer is nil once the call left this process, which makes that list itself."

	| allOutcomes |
	allOutcomes := OrderedCollection new.
	selections withIndexDo: [ :selection :index |
			| notRun notRunCount outcomes stopped testCases uniqueTestCases |
			(self hasTimedOutAt: deadline) ifTrue: [
					notRun := OrderedCollection new.
					notRunCount := self addNotRunStartingAt: index to: notRun.
					^ self
						  timedOutResultFor: allOutcomes
						  interruption: nil
						  notRun: notRun
						  notRunCount: notRunCount ].
			testCases := self testCasesFor: selection.
			uniqueTestCases := suites takeNewAmong: testCases.
			outcomes := OrderedCollection new.
			resultSoFar := [ :outcome |
				               self
					               resultAfter: allOutcomes , outcomes
					               stoppedBy: outcome
					               at: index
					               testCases: testCases
					               uniqueTestCases: uniqueTestCases
					               ran: outcomes size ].
			stopped := self runTestCases: uniqueTestCases until: deadline into: outcomes.
			self isLeft ifTrue: [ ^ nil ].
			stopped ifNotNil: [ ^ resultSoFar value: stopped ].
			allOutcomes addAll: outcomes ].
	^ MCPRunTestsResult outcomes: allOutcomes timedOut: false unrunTests: #(  )
]

{ #category : 'private' }
MCPRunTestsCommand >> runSelectionsUntil: deadline [
	"Runs the selections in order until the deadline, then lists what was not run. The answer is nil once the call left this process."

	| result |
	^ [
		  (self runEachSelectionUntil: deadline) ifNotNil: [ :ran |
				  result := self notingSelectionsWithoutTests: ran.
				  resultSoFar := [ :none | result ].
				  result ] ] ensure: [ self resetResourcesUntil: deadline ]
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> runTestCase: aTestCase into: aResult deadline: deadline [
	"The test's outcome. When the deadline falls while it runs, an outcome that says it was interrupted and where it was, its result discarded since it never finished; when the deadline has already passed, one that says it never started. The flag is set before the timeout unwinds the test, so what stops that unwinding cannot undo it. The test's notifications are resumed outside the deadline, whose TimedOut is one, and so reaches its handler first. A test that handles the timeout itself and runs on is interrupted too, as is one the call left, however it then ends."

	| interrupted limit location process remaining |
	remaining := self millisecondsRemainingUntil: deadline.
	remaining <= 0 ifTrue: [ ^ MCPTestOutcome notStarted: aTestCase ].
	interrupted := false.
	process := Processor activeProcess.
	limit := self timeLimitOf: remaining.
	self resumingNotificationsOf: aTestCase into: aResult during: [
			limit
				value: [
						[ aTestCase run: aResult ]
							on: TimedOut
							do: [ :timeout |
									timeout tag == limit ifTrue: [ location := self locationOf: timeout signalerContext in: aTestCase ].
									timeout pass ] ]
				onTimeout: [
						interrupted := true.
						self liftTimeLimitOf: aTestCase ]
				onHeld: [ self leaveTest: aTestCase heldIn: process ] ].
	^ (interrupted or: [ limit hasInterruptedAgain or: [ self isLeft ] ])
		  ifTrue: [ MCPTestOutcome interrupted: aTestCase location: location ]
		  ifFalse: [ MCPTestOutcome testCase: aTestCase result: aResult ]
]

{ #category : 'private' }
MCPRunTestsCommand >> runTestCases: someTestCases until: deadline into: outcomes [
	"Each test runs into a result of its own, so that SUnit counts it once however many exceptions it raised. Adds the outcome of each test that finished, in order, and answers the first the deadline stops, or nil when it stopped none."

	someTestCases do: [ :each |
			| outcome |
			each resources do: [ :resource | resources addIfNotPresent: resource ].
			outcome := self runTestCase: each into: MCPStructuredTestResult new deadline: deadline.
			outcome isFinished ifFalse: [ ^ outcome ].
			outcomes add: outcome ].
	^ nil
]

{ #category : 'private' }
MCPRunTestsCommand >> runTests [
	"Every selection is resolved and checked before the deadline starts, then they run until it. Both are the caller's code, since building a class's suite runs its own class-side methods, so both run as it runs anywhere else: at the priority Pharo's own runners run tests at, in a process of their own, outside the request that asked for them, which is the caller's: a test sees none, as it sees none run anywhere else. When that process was left behind, what it had done by then is the answer, read in a process like it."

	| result |
	result := self
		          runForCaller: [ :leaving |
				          leave := leaving.
				          MCP outsideAnyRequestDo: [
						          self validateSelections.
						          self runSelectionsUntil: (self deadlineForTimeoutMilliseconds: timeoutMilliseconds) ] ]
		          named: self class processName.
	^ heldAnswer
		  ifNil: [ result ]
		  ifNotNil: [ :answer | self runForCaller: [ MCP outsideAnyRequestDo: answer ] named: self class processName ]
]

{ #category : 'private - not run' }
MCPRunTestsCommand >> selectionForTestCase: aTestCase [
	"The method, in the class of the case. A case that only the suite of another class makes is run by no method of its own class, so that other class is named."

	(suites isHeldByItsClass: aTestCase) ifFalse: [ ^ MCPTestSelectionSpec className: (suites suiteClassOf: aTestCase) name asString ].
	^ MCPTestSelectionSpec className: aTestCase class name asString testMethodName: aTestCase selector asString
]

{ #category : 'accessing' }
MCPRunTestsCommand >> selections [

	^ selections
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> testCaseSuperclassAdviceOn: aStream for: aClass [
	"A class made with no superclass subclasses Object, so the advice says what a test class subclasses and how to change it, with the call to class_update itself, which tools/list advertises."

	aStream
		nextPutAll: aClass superclass name;
		nextPutAll: ', and a test class subclasses TestCase. If ';
		nextPutAll: aClass name;
		nextPutAll: ' is meant to hold tests, make TestCase its superclass with class_update {"name": "';
		nextPutAll: aClass name;
		nextPutAll: '", "superclass": "TestCase"}.'
]

{ #category : 'private - not run' }
MCPRunTestsCommand >> testCasesByClassIn: someTestCases [
	"Each class whose suite holds some of someTestCases, in order, with its cases among them."

	| groups |
	groups := OrderedCollection new.
	someTestCases do: [ :each |
			| suiteClass |
			suiteClass := suites suiteClassOf: each.
			groups
				detect: [ :group | group key == suiteClass ]
				ifFound: [ :group | group value add: each ]
				ifNone: [ groups add: suiteClass -> (OrderedCollection with: each) ] ].
	^ groups
]

{ #category : 'private' }
MCPRunTestsCommand >> testCasesFor: aSelection [

	| testCases testMethodSelector |
	aSelection isPackageSelection ifTrue: [ ^ self testCasesForPackageNamed: aSelection packageName ].
	testCases := suites casesOf: aSelection testClass.
	aSelection testMethodName ifNotNil: [ :testMethodName |
			testMethodSelector := testMethodName asSymbol.
			^ testCases select: [ :each | each selector = testMethodSelector ] ].
	^ testCases
]

{ #category : 'private' }
MCPRunTestsCommand >> testCasesForPackageNamed: aPackageName [

	^ Array streamContents: [ :stream |
		  (self testClassesInPackageNamed: aPackageName) do: [ :testClass | stream nextPutAll: (suites casesOf: testClass) ] ]
]

{ #category : 'private' }
MCPRunTestsCommand >> testClassesInPackageNamed: packageName [

	| package |
	package := MCPImageLookup packageNamed: packageName.
	^ (package definedClasses select: [ :each | each isTestCase and: [ each isAbstract not ] ]) asArray sort: [ :left :right |
		  left name <= right name ]
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> testClassesUsing: aTrait [
	"The test classes that use aTrait, directly or through the traits that use it, sorted by name."

	| classes traits |
	classes := IdentitySet new.
	traits := OrderedCollection with: aTrait.
	[ traits isEmpty ] whileFalse: [
			traits removeFirst users do: [ :each |
					each isTrait
						ifTrue: [ traits add: each ]
						ifFalse: [ each isTestCase ifTrue: [ classes add: each ] ] ] ].
	^ classes asArray sort: [ :left :right | left name <= right name ]
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> textForMethod: aSelectionText notATestOf: aClassName [
	"The class's tests are the answer, so SUnit's rule for a test selector is not spelt out."

	^ String streamContents: [ :stream |
			  stream << aSelectionText << ' is not one of ' << aClassName
			  << '''s tests. Name one of its test methods, or the class to run them all.' ]
]

{ #category : 'private - timeout' }
MCPRunTestsCommand >> timeLimitOf: anInteger [
	"A limit of anInteger milliseconds on a test or on the tearDown of a resource."

	^ MCPTimeLimit
		  milliseconds: anInteger
		  unwinding: self interruptedTearDownTimeLimit asMilliSeconds
		  patience: self libraryCallTimeLimit asMilliSeconds
]

{ #category : 'private' }
MCPRunTestsCommand >> timedOutResultFor: someOutcomes interruption: anOutcomeOrNil notRun: someSelections notRunCount: aCount [
	"After a timeout. One that leaves no test unrun is not reported."

	aCount isZero ifTrue: [ ^ MCPRunTestsResult outcomes: someOutcomes timedOut: false unrunTests: #(  ) ].
	^ (MCPRunTestsResult outcomes: someOutcomes timedOut: true unrunTests: someSelections)
		  interruption: anOutcomeOrNil;
		  notRunCount: aCount;
		  timeoutMilliseconds: timeoutMilliseconds;
		  yourself
]

{ #category : 'accessing' }
MCPRunTestsCommand >> timeoutMilliseconds [

	^ timeoutMilliseconds
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> traitMethodAdviceOn: aStream for: aSelection in: someTestClasses [
	"After the test classes that use the method's trait: the method named in the first of them, by name, that runs it as a test, and which ones do when not all of them do. When none does, the method is a helper, or each of them leaves it out, so their test methods or the classes themselves are named instead."

	| names runners |
	runners := someTestClasses select: [ :each | self isTestSelector: aSelection testMethodName asSymbol in: each ].
	runners ifEmpty: [
			someTestClasses size = 1 ifFalse: [
					^ aStream nextPutAll:
						  'None of them runs that method as a test: name one of their test methods instead, or one of them to run all its tests.' ].
			^ aStream
				  nextPutAll: someTestClasses first name;
				  nextPutAll: ' does not run that method as a test: name one of its test methods instead, or ';
				  nextPutAll: someTestClasses first name;
				  nextPutAll: ' to run them all.' ].
	names := runners collect: [ :each | each name asString ].
	runners size = someTestClasses size
		ifTrue: [
				aStream nextPutAll: (names size = 1
						 ifTrue: [ 'Name ' ]
						 ifFalse: [ 'Name the method in one of them instead, as ' ]) ]
		ifFalse: [
				aStream
					nextPutAll: 'Only ';
					nextPutAll: (MCPCommandError joinedNames: names upTo: 5);
					nextPutAll: (names size = 1
							 ifTrue: [ ' runs that method as a test: name ' ]
							 ifFalse: [ ' run that method as a test: name it in one of them instead, as ' ]) ].
	aStream
		nextPutAll: names first;
		nextPutAll: '>>#';
		nextPutAll: aSelection testMethodName;
		nextPutAll: (names size = 1
				 ifTrue: [ ' instead.' ]
				 ifFalse: [ '.' ])
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> traitTestClassesOn: aStream for: aTrait selection: aSelection [
	"After the words that name the trait: that it is one, and the test classes that run its tests, the first five then how many more, with what to name instead. A method is named in a class that runs it as a test."

	| names users |
	users := self testClassesUsing: aTrait.
	users ifEmpty: [
		^ aStream nextPutAll: ' is a trait, and no test class uses it. A trait''s tests run in the test classes that use it.' ].
	names := users collect: [ :each | each name asString ].
	aStream
		nextPutAll: ' is a trait, and its tests run in the test classes that use it: ';
		nextPutAll: (MCPCommandError joinedNames: names upTo: 5);
		nextPutAll: '. '.
	aSelection hasTestMethod ifTrue: [ ^ self traitMethodAdviceOn: aStream for: aSelection in: users ].
	names size = 1 ifFalse: [ ^ aStream nextPutAll: 'Name one of them instead.' ].
	aStream
		nextPutAll: 'Name ';
		nextPutAll: names first;
		nextPutAll: ' instead.'
]

{ #category : 'private - validation' }
MCPRunTestsCommand >> validateSelections [
	"Every name is resolved first, in the order the selections come, packages, classes, methods: the first that names nothing refuses the call alone, in the lookup's words. Then every selection that is no test is refused, all in one refusal. Either way nothing has run."

	selections do: [ :each | self resolve: each ].
	self refuseSelectionsThatAreNotTests
]

{ #category : 'accessing' }
MCPRunTestsCommand >> warnings [
	"What went wrong around the tests, which their outcomes do not say."

	^ warnings asArray
]
