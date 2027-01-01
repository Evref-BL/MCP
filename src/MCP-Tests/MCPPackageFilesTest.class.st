"
Which bytes and names the files of a package have after an export, for each way in which the writer's files can differ from those of the checkout.
"
Class {
	#name : 'MCPPackageFilesTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Utilities',
	#package : 'MCP-Tests',
	#tag : 'Utilities'
}

{ #category : 'helpers' }
MCPPackageFilesTest >> resultBefore: filesBefore unchanged: filesUnchanged after: filesAfter [
	"The files have a string here for their bytes."

	| sides |
	sides := {
		         filesBefore.
		         filesUnchanged.
		         filesAfter } collect: [ :each | (each collect: [ :file | file key -> file value asByteArray ]) asDictionary ].
	^ ((MCPPackageFiles before: sides first unchanged: sides second after: sides third) result associations collect: [ :each |
		   each key -> each value asString ]) asArray sort: [ :a :b | a key <= b key ]
]

{ #category : 'tests' }
MCPPackageFilesTest >> testAChangedFileIsTakenAsWritten [

	self
		assert: (self
				 resultBefore: { ('p/a.st' -> 'old') }
				 unchanged: { ('p/a.st' -> 'old, rewritten') }
				 after: { ('p/a.st' -> 'new, rewritten') })
		equals: { ('p/a.st' -> 'new, rewritten') }
]

{ #category : 'tests' }
MCPPackageFilesTest >> testAChangedFileKeepsTheCaseOfItsName [

	self
		assert:
		(self resultBefore: { ('p/aB.st' -> 'old') } unchanged: { ('p/ab.st' -> 'old, rewritten') } after: { ('p/ab.st' -> 'new') })
		equals: { ('p/aB.st' -> 'new') }
]

{ #category : 'tests' }
MCPPackageFilesTest >> testAChangedFileKeepsTheNameThatHeldTheSame [
	"The writer named the method + by another file in other versions of the format."

	self
		assert: (self
				 resultBefore: { ('p/+.st' -> ('old' , String crlf)) }
				 unchanged: { ('p/^plus.st' -> ('old' , String lf)) }
				 after: { ('p/^plus.st' -> 'new') })
		equals: { ('p/+.st' -> 'new') }
]

{ #category : 'tests' }
MCPPackageFilesTest >> testAFileThatComesOutAlikeKeepsItsBytesAndItsName [

	self
		assert: (self
				 resultBefore: {
						 ('p/aB.st' -> 'as it was').
						 ('p/notes' -> 'no writer writes this') }
				 unchanged: { ('p/ab.st' -> 'rewritten') }
				 after: { ('p/ab.st' -> 'rewritten') })
		equals: {
				('p/aB.st' -> 'as it was').
				('p/notes' -> 'no writer writes this') }
]

{ #category : 'tests' }
MCPPackageFilesTest >> testANewFileIsAdded [

	self
		assert: (self resultBefore: { ('p/a.st' -> 'a') } unchanged: { ('p/a.st' -> 'a') } after: {
					 ('p/a.st' -> 'a').
					 ('p/b.st' -> 'b') })
		equals: {
				('p/a.st' -> 'a').
				('p/b.st' -> 'b') }
]

{ #category : 'tests' }
MCPPackageFilesTest >> testARemovedFileGoesUnderItsFormerName [

	self assertEmpty: (self resultBefore: { ('p/aB.st' -> 'old') } unchanged: { ('p/ab.st' -> 'rewritten') } after: #(  ))
]
