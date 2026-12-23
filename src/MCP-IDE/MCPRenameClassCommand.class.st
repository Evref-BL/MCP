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
MCPRenameClassCommand >> check [

	| class |
	class := self currentClass.
	self refactoring checkPreconditions.
	^ class
]

{ #category : 'executing' }
MCPRenameClassCommand >> execute [

	self currentClass.
	self refactoring execute.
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
MCPRenameClassCommand >> refactoring [
	"The refactoring is given the name of the class: rename:to: takes the class itself on Pharo 9, and its name from Pharo 10 on."

	^ ReRenameClassRefactoring new className: self className newName: self newClassName
]
