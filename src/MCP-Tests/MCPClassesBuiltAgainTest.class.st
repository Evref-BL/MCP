"
Tests for MCPClassesBuiltAgain, with changes written as Pharo 13 logs them, so that they run on every Pharo.

The class low is below the class high, and both use a trait.
"
Class {
	#name : 'MCPClassesBuiltAgainTest',
	#superclass : 'MCPTestCase',
	#instVars : [
		'low',
		'high',
		'trait'
	],
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'private - changes' }
MCPClassesBuiltAgainTest >> additionOf: aClass [

	^ EpClassAddition class: aClass
]

{ #category : 'private - changes' }
MCPClassesBuiltAgainTest >> additionsBuiltAgainIn: someChanges [

	^ self additionsBuiltAgainIn: someChanges savedNames: #(  )
]

{ #category : 'private - changes' }
MCPClassesBuiltAgainTest >> additionsBuiltAgainIn: someChanges savedNames: someClassNames [

	| classesBuiltAgain |
	classesBuiltAgain := MCPClassesBuiltAgain new
		                     savedNameBlock: [ :name | someClassNames includes: name ];
		                     yourself.
	^ someChanges flatCollect: [ :each | classesBuiltAgain additionsBuiltAgainFor: each ]
]

{ #category : 'private - changes' }
MCPClassesBuiltAgainTest >> changesOfTrait [
	"What Pharo 13 logs when a slot is added to the trait."

	^ {
		  (self additionOf: low).
		  (self additionOf: high).
		  (self additionOf: low).
		  (EpTraitAddition trait: trait).
		  (EpTraitModification oldTrait: trait newTrait: trait) }
]

{ #category : 'private - classes' }
MCPClassesBuiltAgainTest >> fixtureClassNames [

	^ #( 'MCPClassesBuiltAgainTempTrait' 'MCPClassesBuiltAgainTempHigh' 'MCPClassesBuiltAgainTempLow' )
]

{ #category : 'running' }
MCPClassesBuiltAgainTest >> setUp [

	super setUp.
	trait := self createTraitNamed: 'MCPClassesBuiltAgainTempTrait' slots: #( shared ).
	high := self createClassNamed: 'MCPClassesBuiltAgainTempHigh' superclassName: 'Object' traits: { trait name }.
	low := self createClassNamed: 'MCPClassesBuiltAgainTempLow' superclassName: high name traits: { trait name }
]

{ #category : 'tests' }
MCPClassesBuiltAgainTest >> testAClassAddedBeforeALoggedChangeAloneIsNew [
	"A Pharo later than 13 does not log the classes it builds again."

	self assertEmpty: (self additionsBuiltAgainIn: {
				 (self additionOf: low).
				 (EpClassModification oldClass: high newClass: high) })
]

{ #category : 'tests' }
MCPClassesBuiltAgainTest >> testAClassAddedBeforeARenamingIsNew [
	"The class that has the name after a renaming may be another one."

	| changes |
	changes := self changesOfTrait.
	self
		assertCollection: (self additionsBuiltAgainIn: {
					 (self additionOf: low).
					 (EpBehaviorNameChange oldName: #Before newName: low name class: low) } , changes)
		hasSameElements: changes allButLast
]

{ #category : 'tests' }
MCPClassesBuiltAgainTest >> testAClassAddedOnceMoreIsNew [

	| changes |
	changes := self changesOfTrait.
	self assertCollection: (self additionsBuiltAgainIn: { (self additionOf: low) } , changes) hasSameElements: {
			changes second.
			changes fourth }
]

{ #category : 'tests' }
MCPClassesBuiltAgainTest >> testAClassThatTookTheNameOfARemovedOneIsNew [

	| changes |
	changes := {
		           (EpClassRemoval class: low).
		           (self additionOf: low) } , self changesOfTrait.
	self assertCollection: (self additionsBuiltAgainIn: changes savedNames: { low name asString }) hasSameElements: {
			(changes at: 4).
			(changes at: 6) }
]

{ #category : 'tests' }
MCPClassesBuiltAgainTest >> testAClassThereAtTheSaveIsNotNewWhenPharoBuiltItOnceMore [

	| changes |
	changes := { (self additionOf: low) } , self changesOfTrait.
	self
		assertCollection: (self additionsBuiltAgainIn: changes savedNames: { low name asString })
		hasSameElements: changes allButLast
]

{ #category : 'tests' }
MCPClassesBuiltAgainTest >> testExplainsAnAdditionForEachWayToTheTrait [

	| changes |
	changes := self changesOfTrait.
	self assertCollection: (self additionsBuiltAgainIn: changes) hasSameElements: changes allButLast
]
