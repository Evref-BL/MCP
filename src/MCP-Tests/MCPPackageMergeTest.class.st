"
What a merge writes and refuses, for each way in which the image, the base and the files can differ. The definitions are symbols here: a merge only compares them.
"
Class {
	#name : 'MCPPackageMergeTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Utilities',
	#package : 'MCP-Tests',
	#tag : 'Utilities'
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
MCPPackageMergeTest >> testAClassOnlyOneSideRemovedIsNoConflict [
	"The other side has it as the base does. A method that the files keep of it extends a class of another package from now on."

	| base extended merge |
	base := {
		        (#( Alpha ) -> #class).
		        (#( Alpha one false ) -> #one) } asDictionary.
	extended := { (#( Alpha one false ) -> #extension) } asDictionary.
	merge := MCPPackageMerge
		         image: base
		         base: base
		         files: extended
		         known: nil.
	self assertEmpty: merge changedKeys.
	merge := MCPPackageMerge
		         image: extended
		         base: base
		         files: base
		         known: nil.
	self assertEmpty: merge overwrittenKeys.
	self assert: merge mergedDefinitions asArray equals: #( #extension )
]

{ #category : 'tests' }
MCPPackageMergeTest >> testAClassTheFilesRemovedAndTheImageAddedAMethodToIsOverwritten [
	"The method would have no class in the files. Adopted, the class is written whole, as the image has it."

	| base files image known merge |
	base := {
		        (#( Alpha ) -> #class).
		        (#( Alpha one false ) -> #one).
		        (#( Beta ) -> #other) } asDictionary.
	files := { (#( Beta ) -> #other) } asDictionary.
	image := base copy.
	image at: #( Alpha two false ) put: #two.
	merge := MCPPackageMerge
		         image: image
		         base: base
		         files: files
		         known: nil.
	self assertCollection: merge overwrittenKeys hasSameElements: #( #( Alpha ) #( Alpha one false ) ).

	known := Dictionary new.
	merge acceptedDefinitions do: [ :each | known at: (image keyAtValue: each) put: each ].
	merge := MCPPackageMerge
		         image: image
		         base: base
		         files: files
		         known: known.
	self assertEmpty: merge overwrittenKeys.
	self assertCollection: merge mergedDefinitions hasSameElements: #( #class #one #two #other )
]

{ #category : 'tests' }
MCPPackageMergeTest >> testAClassTheImageRemovedAndTheFilesAddedAMethodToIsOverwritten [
	"Their method would go with the class. Adopted, it does."

	| base files merge |
	base := {
		        (#( Alpha ) -> #class).
		        (#( Alpha one false ) -> #one) } asDictionary.
	files := base copy.
	files at: #( Alpha two false ) put: #two.
	merge := MCPPackageMerge
		         image: Dictionary new
		         base: base
		         files: files
		         known: nil.
	self assertCollection: merge overwrittenKeys hasSameElements: #( #( Alpha two false ) ).

	self assertCollection: merge acceptedDefinitions hasSameElements: #( #class #one #two ).
	merge := MCPPackageMerge
		         image: Dictionary new
		         base: base
		         files: files
		         known: files.
	self assertEmpty: merge overwrittenKeys.
	self assertEmpty: merge mergedDefinitions
]

{ #category : 'tests' }
MCPPackageMergeTest >> testAMethodOfAClassNeitherSideDefinesIsWritten [
	"An extension of a class of another package."

	| image merge |
	image := { (#( Alpha one false ) -> #one) } asDictionary.
	merge := MCPPackageMerge
		         image: image
		         base: Dictionary new
		         files: { (#( Alpha two false ) -> #two) } asDictionary
		         known: nil.
	self assertEmpty: merge overwrittenKeys.
	self assertCollection: merge mergedDefinitions hasSameElements: #( #one #two )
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

	<ignoreChanelCleaners: #( ChanelTestEmptyAssertionsCleaner )>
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

{ #category : 'tests' }
MCPPackageMergeTest >> testWhatTheImageAndTheFilesHoldAlikeIsAgreed [
	"Each row has what the image, the image's knowledge of the files, and the files hold of a definition, then what is agreed. What was known stands for the rest."

	{
		#( #new #old #new #new ).
		#( #new nil #new #new ).
		{ nil. #old. nil. nil }.
		#( #old #old #new #old ).
		#( #new #old #other #old ).
		{ #new. nil. nil. nil } } do: [ :row |
			| merge |
			merge := self
				         mergeOf: row first
				         base: #base
				         files: row third
				         known: row second.
			self assert: merge agreedDefinitions asArray equals: (row fourth ifNil: [ #(  ) ] ifNotNil: [ :definition | { definition } ]) ]
]
