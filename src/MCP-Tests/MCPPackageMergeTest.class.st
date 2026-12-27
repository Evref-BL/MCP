"
What a merge writes and refuses, for each way in which the image, the base and the files can differ. The definitions are symbols here: a merge only compares them.
"
Class {
	#name : 'MCPPackageMergeTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests',
	#package : 'MCP-Tests'
}

{ #category : 'helpers' }
MCPPackageMergeTest >> mergeOf: anImageValue base: aBaseValue files: aFilesValue known: aKnownValue [
	"A merge of one definition, which a side given nil does not hold."

	| sides |
	sides := {
		         anImageValue.
		         aBaseValue.
		         aFilesValue.
		         aKnownValue } collect: [ :each | each ifNil: [ Dictionary new ] ifNotNil: [ { (#key -> each) } asDictionary ] ].
	^ MCPPackageMerge
		  image: sides first
		  base: sides second
		  files: sides third
		  known: sides fourth
]

{ #category : 'tests' }
MCPPackageMergeTest >> testAdoptedFilesGiveWayToTheImage [
	"The caller accepted what both changed: known as the files have it, the image's is written."

	| accepted merge |
	accepted := (self
		             mergeOf: #image
		             base: #base
		             files: #other
		             known: #base) acceptedDefinitions.
	self assert: accepted asArray equals: #( #other ).
	merge := self
		         mergeOf: #image
		         base: #base
		         files: #other
		         known: accepted first.
	self assertEmpty: merge overwrittenKeys.
	self assert: merge mergedDefinitions asArray equals: #( #image )
]

{ #category : 'tests' }
MCPPackageMergeTest >> testAnExportTakenBackIsWrittenBack [
	"The image exported a definition and holds again what the base does."

	| merge |
	merge := self
		         mergeOf: #base
		         base: #base
		         files: #exported
		         known: #exported.
	self assertEmpty: merge overwrittenKeys.
	self assert: merge mergedDefinitions asArray equals: #( #base )
]

{ #category : 'tests' }
MCPPackageMergeTest >> testAnExportUndoneInTheFilesIsRestored [

	| merge |
	merge := self
		         mergeOf: #exported
		         base: #base
		         files: #base
		         known: #exported.
	self assertEmpty: merge overwrittenKeys.
	self assertCollection: merge restoredKeys hasSameElements: #( #key )
]

{ #category : 'tests' }
MCPPackageMergeTest >> testFilesAloneChangedStay [
	"Added, changed or removed in the files only: the image has nothing to write."

	{
		{ nil. nil. #other }.
		{ #base. #base. #other }.
		{ #base. #base. nil } } do: [ :each |
			| merge |
			merge := self
				         mergeOf: each first
				         base: each second
				         files: each third
				         known: each second.
			self assertEmpty: merge changedKeys.
			self assert: merge mergedDefinitions asArray equals: (each third ifNil: [ #(  ) ] ifNotNil: [ :value | { value } ]) ]
]

{ #category : 'tests' }
MCPPackageMergeTest >> testImageAloneChangedIsWritten [
	"Added, changed or removed in the image only."

	{
		{ #image. nil }.
		{ #image. #base }.
		{ nil. #base } } do: [ :each |
			| merge |
			merge := self
				         mergeOf: each first
				         base: each second
				         files: each second
				         known: each second.
			self deny: merge isEmpty.
			self assertEmpty: merge overwrittenKeys.
			self assert: merge mergedDefinitions asArray equals: (each first ifNil: [ #(  ) ] ifNotNil: [ :value | { value } ]) ]
]

{ #category : 'tests' }
MCPPackageMergeTest >> testTheSameChangeOnBothSidesIsNone [

	self assertEmpty: (self
			 mergeOf: #same
			 base: #base
			 files: #same
			 known: #base) changedKeys.
	self assertEmpty: (self
			 mergeOf: nil
			 base: #base
			 files: nil
			 known: #base) changedKeys
]

{ #category : 'tests' }
MCPPackageMergeTest >> testWhatBothSidesChangedIsOverwritten [

	{
		{ #image. #other }.
		{ nil. #other }.
		{ #image. nil } } do: [ :each |
			self
				assertCollection: (self
						 mergeOf: each first
						 base: #base
						 files: each second
						 known: #base) overwrittenKeys
				hasSameElements: #( #key ) ]
]
