"
Renames a class using the refactoring engine, which updates every reference to it, and answers the renamed class.
"
Class {
	#name : 'MCPRenameClassCommand',
	#superclass : 'MCPClassCommand',
	#instVars : [
		'newClassName'
	],
	#category : 'MCP-IDE-Commands',
	#package : 'MCP-IDE',
	#tag : 'Commands'
}

{ #category : 'instance creation' }
MCPRenameClassCommand class >> className: aClassName newClassName: aNewClassName [

	^ self new
		  className: aClassName;
		  newClassName: aNewClassName;
		  yourself
]

{ #category : 'executing' }
MCPRenameClassCommand >> checkAfter: aDefinitionCommand [
	"Planning the changes finds what Pharo refuses, a variable that has the new name among it, and changes nothing. The class has in the refactoring's model the variables that aDefinitionCommand leaves it."

	| class refactoring |
	class := self currentClass.
	refactoring := self refactoring.
	aDefinitionCommand applyToModel: refactoring model.
	self plan: refactoring.
	^ class
]

{ #category : 'executing' }
MCPRenameClassCommand >> execute [
	"Pharo 14 lists the methods to change after the rename, under the name the class then no longer has, where the other versions list them inside it: a method of the class that names it would not be found."

	| changes refactoring rename |
	self currentClass.
	refactoring := self refactoring.
	self plan: refactoring.
	changes := refactoring changes.
	rename := changes changes first.
	changes changes allButFirst do: [ :each | rename addChange: each ].
	changes changes: { rename } asOrderedCollection.
	self compilingUndeclaredVariables: [ refactoring performChanges ].
	^ self class environment at: self newClassName asSymbol
]

{ #category : 'accessing' }
MCPRenameClassCommand >> newClassName [

	^ newClassName
]

{ #category : 'accessing' }
MCPRenameClassCommand >> newClassName: aString [

	newClassName := aString
]

{ #category : 'private' }
MCPRenameClassCommand >> plan: aRefactoring [
	"Pharo 14 and later warn of a variable that has the new name, where the other versions refuse it. The rename does not go past it, so it is no warning to force."

	[ self planChangesOf: aRefactoring ]
		on: RBRefactoringWarning
		do: [ :warning | RBRefactoringError signal: warning messageText trimRight ]
]

{ #category : 'private' }
MCPRenameClassCommand >> refactoring [
	"The refactoring is given the name of the class: rename:to: takes the class itself on Pharo 9, and its name from Pharo 10 on."

	^ ReRenameClassRefactoring new className: self className newName: self newClassName
]
