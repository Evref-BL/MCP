"
Tests that a critique run that stops and goes on finds what one that never stops finds.
"
Class {
	#name : 'MCPCritiqueRunTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Critiques',
	#package : 'MCP-Tests',
	#tag : 'Critiques'
}

{ #category : 'private' }
MCPCritiqueRunTest >> entriesOfAWholeRun [

	| run |
	run := self runThat: [ ].
	[ run isComplete ] whileFalse: [ run step ].
	^ run entries
]

{ #category : 'private' }
MCPCritiqueRunTest >> runThat: aBlock [
	"A run of every rule over a class, which evaluates aBlock before each rule runs on each entity."

	^ MCPCritiqueRun
		  ruleClasses: (ReRuleManager visibleRuleClasses asArray sort: [ :left :right | left name <= right name ])
		  scope: (MCPCritiqueScope on: (MCPCompiledMethodScopeQuery new
					    classNames: { MCPMethodStyleRule name };
					    yourself))
		  runsOn: [ :rule :entity |
				  aBlock value.
				  true ]
		  entry: [ :critique :rule :entity | rule class name -> entity printString ]
]

{ #category : 'tests' }
MCPCritiqueRunTest >> testAStepThatIsCutIsDoneAgain [
	"Every step is cut once, and then done."

	| cut run |
	cut := false.
	run := self runThat: [ (cut := cut not) ifTrue: [ Error signal ] ].
	[ run isComplete ] whileFalse: [ [ run step ] onErrorDo: [ ] ].
	self assert: run entries equals: self entriesOfAWholeRun
]

{ #category : 'tests' }
MCPCritiqueRunTest >> testForgettingTheTreesBetweenStepsChangesNoHit [

	| run |
	run := self runThat: [ ].
	[ run isComplete ] whileFalse: [
			run step.
			run forgetTrees ].
	self denyEmpty: run entries.
	self assert: run entries equals: self entriesOfAWholeRun
]

{ #category : 'tests' }
MCPCritiqueRunTest >> testSaysHowManyRulesAreDone [

	| run |
	run := MCPCritiqueRun
		       ruleClasses: {
				       ReNoClassCommentRule.
				       ReLongMethodsRule }
		       scope: (MCPCritiqueScope on: (MCPCompiledMethodScopeQuery new
					         classNames: { self class name };
					         yourself))
		       runsOn: [ :rule :entity | true ]
		       entry: [ :critique :rule :entity | critique ].
	self assert: run progressText equals: '0 of 2 rules are done.'.
	[ run doneRuleCount = 0 ] whileTrue: [ run step ].
	self assert: run progressText equals: '1 of 2 rules are done.'.
	[ run isComplete ] whileFalse: [ run step ].
	self assert: run progressText equals: '2 of 2 rules are done.'
]
