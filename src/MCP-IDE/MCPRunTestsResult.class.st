"
The tests a test_run call ran, counted and grouped for its answer.

It counts each test once, from the outcomes of the selections it ran, lists each under its own outcome alone, and says each issue once: the issues of the same kind, error class, message and places, across tests, are one entry naming every test they hit. It also names the tests that still refer to removed classes, grouped by those classes, with the methods that still hold a removed class whose name a class has again, and the selections that selected no test, and lists what a timeout left to run as test_run arguments.
"
Class {
	#name : 'MCPRunTestsResult',
	#superclass : 'MCPResult',
	#instVars : [
		'timedOut',
		'unrunTests',
		'interruption',
		'notRunCount',
		'timeoutMilliseconds',
		'withoutTests',
		'outcomes'
	],
	#category : 'MCP-IDE-Results',
	#package : 'MCP-IDE',
	#tag : 'Results'
}

{ #category : 'instance creation' }
MCPRunTestsResult class >> outcomes: someOutcomes timedOut: aBoolean unrunTests: testCollection [

	^ self new initializeOutcomes: someOutcomes timedOut: aBoolean unrunTests: testCollection
]

{ #category : 'converting' }
MCPRunTestsResult >> addTimeoutTo: data [
	"A timeout is reported only when it left tests unrun: the call's timeout, the test it interrupted, how many tests were not run and the test_run arguments that run them."

	data at: #timedOut put: true.
	self timeoutMilliseconds ifNotNil: [ :milliseconds | data at: #timeoutMilliseconds put: milliseconds ].
	self interruption ifNotNil: [ :outcome | data at: #interrupted put: (self interruptedDictionaryFor: outcome) ].
	data at: #notRunCount put: self notRunCount.
	data at: #notRun put: self notRunDictionary
]

{ #category : 'converting' }
MCPRunTestsResult >> asDictionary [
	"The counts, each test counted once and a count of none left out but for the run and the passes; each issue once, naming every test it hit; the tests that still refer to removed classes, and the classes among those that exist again; the selections that held no test; and what a timeout left to run."

	| data |
	data := Dictionary new.
	data at: #runCount put: self runCount.
	data at: #passedCount put: self passedCount.
	{
		(#failureCount -> self failureCount).
		(#errorCount -> self errorCount).
		(#skippedCount -> self skippedCount) } do: [ :each | each value isZero ifFalse: [ data at: each key put: each value ] ].
	{
		(#failures -> self failureDictionaries).
		(#errors -> self errorDictionaries).
		(#skipped -> self skippedDictionaries).
		(#removedClassReferences -> self removedClassReferenceEntries).
		(#classesDefinedAgain -> self classesDefinedAgainEntries).
		(#withoutTests -> self withoutTestsEntries) } do: [ :each | each value ifNotEmpty: [ data at: each key put: each value ] ].
	self timedOut ifTrue: [ self addTimeoutTo: data ].
	^ data
]

{ #category : 'converting' }
MCPRunTestsResult >> classesDefinedAgainEntries [
	"One entry per class removed since that tests which ran still refer to, when a class of that name exists again, sorted by name: the class, and the methods of those tests that still refer to its removed copy, each once. A class created again under the removed one's name takes over its references, but one renamed to that name does not, and leaves those methods holding the removed copy until they are compiled again."

	| methodsByClassName |
	methodsByClassName := Dictionary new.
	self outcomesReferringToRemovedClasses do: [ :outcome |
			outcome removedClassNames do: [ :name |
					(self isClassDefinedAgain: name) ifTrue: [
							| methods |
							methods := methodsByClassName at: name ifAbsentPut: [ OrderedCollection new ].
							(outcome methodsReferringToRemovedClassNamed: name) do: [ :each | methods addIfNotPresent: each ] ] ] ].
	^ methodsByClassName keys sort collect: [ :name |
			  Dictionary new
				  at: #class put: name;
				  at: #methods put: (methodsByClassName at: name) asArray;
				  yourself ]
]

{ #category : 'converting' }
MCPRunTestsResult >> countOf: aSelector [

	^ self outcomes count: [ :each | each perform: aSelector ]
]

{ #category : 'converting' }
MCPRunTestsResult >> entryForIssueGroup: someTestIssues [
	"The tests an issue hit, each once, and what it says. A failed test names the class only of an error, and a test in error that of a failed assertion too, which tells the two apart. A statement is said only for a group of one test, so that tests failing the same way still group. A note follows from the error class and message, so it is the group's. Empty fields are left out."

	| data issue outcome |
	outcome := someTestIssues first key.
	issue := someTestIssues first value.
	data := Dictionary new.
	data at: #tests put: (self testNamesOf: (someTestIssues collect: [ :each | each key ])).
	outcome isSkipped ifTrue: [
			(issue at: #message) ifNotEmpty: [ :reason | data at: #reason put: reason ].
			^ data ].
	(outcome isError or: [ (issue at: #kind) = 'error' ]) ifTrue: [ data at: #errorClass put: (issue at: #errorClass) asString ].
	(issue at: #message) ifNotEmpty: [ :message | data at: #message put: message ].
	(issue at: #locations) ifNotEmpty: [ :locations | data at: #locations put: locations asArray ].
	(issue at: #removedClasses ifAbsent: [ #(  ) ]) ifNotEmpty: [ :names | data at: #removedClasses put: names asArray ].
	someTestIssues size = 1 ifTrue: [ issue at: #statement ifPresent: [ :statement | data at: #statement put: statement ] ].
	issue at: #note ifPresent: [ :note | data at: #note put: note ].
	^ data
]

{ #category : 'converting' }
MCPRunTestsResult >> errorCount [

	^ self countOf: #isError
]

{ #category : 'converting' }
MCPRunTestsResult >> errorDictionaries [

	^ self issueEntriesOf: 'error'
]

{ #category : 'converting' }
MCPRunTestsResult >> failureCount [

	^ self countOf: #isFailure
]

{ #category : 'converting' }
MCPRunTestsResult >> failureDictionaries [

	^ self issueEntriesOf: 'failure'
]

{ #category : 'initialization' }
MCPRunTestsResult >> initializeOutcomes: someOutcomes timedOut: aBoolean unrunTests: testCollection [

	outcomes := someOutcomes asArray.
	timedOut := aBoolean.
	unrunTests := testCollection asArray
]

{ #category : 'converting' }
MCPRunTestsResult >> interruptedDictionaryFor: anOutcome [
	"The test a timeout interrupted, where it was unless that was the test method, and whether it is held there still."

	| entry |
	entry := Dictionary new.
	entry at: #test put: anOutcome name.
	anOutcome location ifNotNil: [ :location | entry at: #location put: location ].
	anOutcome isHeld ifTrue: [ entry at: #held put: true ].
	^ entry
]

{ #category : 'accessing' }
MCPRunTestsResult >> interruption [
	"The test the timeout interrupted, as an outcome that says where it was, or nil when the deadline fell between tests."

	^ interruption
]

{ #category : 'accessing' }
MCPRunTestsResult >> interruption: anOutcomeOrNil [

	interruption := anOutcomeOrNil
]

{ #category : 'private' }
MCPRunTestsResult >> isClassDefinedAgain: aClassName [
	"Whether a class other than the removed one holds aClassName in the image now."

	^ self class environment
		  at: aClassName asSymbol
		  ifPresent: [ :global | global isBehavior and: [ global isObsolete not ] ]
		  ifAbsent: [ false ]
]

{ #category : 'converting' }
MCPRunTestsResult >> issueEntriesOf: anOutcome [
	"One entry per issue of the tests with anOutcome, said once for every test it hit, in the order the first of those tests ran."

	^ (self issueGroupsOf: anOutcome) collect: [ :each | self entryForIssueGroup: each ] as: Array
]

{ #category : 'converting' }
MCPRunTestsResult >> issueGroupsOf: anOutcome [
	"The issues of the tests with anOutcome, as groups of test -> issue: issues with the same error class, message and places, across tests, are one group. A test is listed under its own outcome alone, whatever kinds of issue it raised. A skip's line says no place, so skips are grouped by their reason alone. An unexpected pass raised nothing, so its issue has no error class."

	| groups |
	groups := OrderedCollection new.
	self outcomes select: [ :each | each outcome = anOutcome ] thenDo: [ :outcome |
			outcome issues do: [ :issue |
					| key |
					key := {
						       (issue at: #errorClass ifAbsent: [ '' ]) asString.
						       (issue at: #message).
						       (outcome isSkipped
							        ifTrue: [ #(  ) ]
							        ifFalse: [ (issue at: #locations) asArray ]) }.
					(groups detect: [ :each | each key = key ] ifNone: [ groups add: key -> OrderedCollection new ]) value add: outcome -> issue ] ].
	^ groups collect: [ :each | each value asArray ] as: Array
]

{ #category : 'accessing' }
MCPRunTestsResult >> notRunCount [
	"How many tests a timeout left unrun: the interrupted one, the rest of its selection and the later selections' tests no earlier one ran."

	^ notRunCount ifNil: [ 0 ]
]

{ #category : 'accessing' }
MCPRunTestsResult >> notRunCount: anInteger [

	notRunCount := anInteger
]

{ #category : 'converting' }
MCPRunTestsResult >> notRunDictionary [
	"What a timeout left to run, as test_run arguments."

	| notRun |
	notRun := Dictionary new.
	{
		(#packages -> self unrunPackageNames).
		(#classes -> self unrunClassNames).
		(#methods -> self unrunMethodReferences) } do: [ :each | each value ifNotEmpty: [ notRun at: each key put: each value ] ].
	^ notRun
]

{ #category : 'accessing' }
MCPRunTestsResult >> outcomes [
	"Every test that finished, each once, in the order they ran."

	^ outcomes
]

{ #category : 'private' }
MCPRunTestsResult >> outcomesReferringToRemovedClasses [
	"The tests that ran and still refer to classes removed since, in the order they ran. A skipped test ran nothing of them."

	^ self outcomes select: [ :each | each isSkipped not and: [ each removedClassReferences isNotEmpty ] ]
]

{ #category : 'converting' }
MCPRunTestsResult >> passedCount [

	^ self countOf: #isPassed
]

{ #category : 'converting' }
MCPRunTestsResult >> removedClassReferenceEntries [
	"One entry per set of classes removed since that tests which ran still refer to, in the order the first of those tests ran: the classes, by their own names, sorted, so that tests naming them in any order share an entry, and the tests."

	| groups |
	groups := OrderedCollection new.
	self outcomesReferringToRemovedClasses do: [ :outcome |
			| names |
			names := outcome removedClassNames.
			(groups detect: [ :each | each key = names ] ifNone: [ groups add: names -> OrderedCollection new ]) value add: outcome ].
	^ groups
		  collect: [ :each |
				  Dictionary new
					  at: #classes put: each key;
					  at: #tests put: (self testNamesOf: each value);
					  yourself ]
		  as: Array
]

{ #category : 'converting' }
MCPRunTestsResult >> runCount [
	"As SUnit counts a run: the tests that passed, failed or erred, skipped ones left out. Each test counts once, however many exceptions it raised."

	^ self passedCount + self failureCount + self errorCount
]

{ #category : 'converting' }
MCPRunTestsResult >> skippedCount [

	^ self countOf: #isSkipped
]

{ #category : 'converting' }
MCPRunTestsResult >> skippedDictionaries [

	^ self issueEntriesOf: 'skipped'
]

{ #category : 'converting' }
MCPRunTestsResult >> testNamesOf: someOutcomes [
	"The tests' names, each once, in the order they ran. A class can make several cases of one method, which its answer cannot tell apart, so their name says how many they are: ZooTest>>#testFeeding (2 cases)."

	| counts names |
	names := someOutcomes collect: [ :each | each name ].
	counts := names asBag.
	^ (MCPScopeQuery distinctNamesAmong: names) collect: [ :each |
			  (counts occurrencesOf: each) = 1
				  ifTrue: [ each ]
				  ifFalse: [
						  '{1} ({2} cases)' format: {
								  each.
								  (counts occurrencesOf: each) } ] ]
]

{ #category : 'accessing' }
MCPRunTestsResult >> timedOut [

	^ timedOut
]

{ #category : 'accessing' }
MCPRunTestsResult >> timeoutMilliseconds [
	"The call's timeout, once it has fallen."

	^ timeoutMilliseconds
]

{ #category : 'accessing' }
MCPRunTestsResult >> timeoutMilliseconds: anInteger [

	timeoutMilliseconds := anInteger
]

{ #category : 'converting' }
MCPRunTestsResult >> unrunClassNames [

	^ MCPScopeQuery distinctNamesAmong: (Array streamContents: [ :stream |
				   self unrunTests do: [ :selection |
					   (selection isPackageSelection not and: [ selection hasTestMethod not ]) ifTrue: [ stream nextPut: selection className ] ] ])
]

{ #category : 'converting' }
MCPRunTestsResult >> unrunMethodReferences [

	^ MCPScopeQuery distinctNamesAmong: (Array streamContents: [ :stream |
			   self unrunTests do: [ :selection | selection hasTestMethod ifTrue: [ stream nextPut: selection displayName ] ] ])
]

{ #category : 'converting' }
MCPRunTestsResult >> unrunPackageNames [

	^ MCPScopeQuery distinctNamesAmong: (Array streamContents: [ :stream |
			   self unrunTests do: [ :selection | selection isPackageSelection ifTrue: [ stream nextPut: selection packageName ] ] ])
]

{ #category : 'accessing' }
MCPRunTestsResult >> unrunTests [

	^ unrunTests
]

{ #category : 'accessing' }
MCPRunTestsResult >> withoutTests [
	"The selections that selected no test, in selection order."

	^ withoutTests ifNil: [ #(  ) ]
]

{ #category : 'accessing' }
MCPRunTestsResult >> withoutTests: someSelections [

	withoutTests := someSelections
]

{ #category : 'converting' }
MCPRunTestsResult >> withoutTestsEntries [
	"One entry per selection that selected no test, in selection order: the selection, as a refusal names it, and why."

	^ self withoutTests collect: [ :each |
			  Dictionary new
				  at: #selection put: each resolvedName;
				  at: #reason put: 'has no tests';
				  yourself ]
]
