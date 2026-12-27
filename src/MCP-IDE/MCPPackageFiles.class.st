"
What an export leaves in the directory of one package, so that only the files that hold a change differ.

The writers write a package whole and in their own way, which is not always the way of its files. So an export writes a package twice: first what its files hold, then what they are to hold. I compare the two. A file that comes out alike both times holds no change, and keeps the bytes and the name it had before. A file that comes out otherwise is taken as the writer wrote it, under the name it had before.

before, unchanged and after are the bytes of the files by path: before the export, once it wrote what the files held, and once it wrote the rest.

	files := MCPPackageFiles
		         before: { ('src/timeStamp.st' -> #[ 1 ]) } asDictionary
		         unchanged: { ('src/timestamp.st' -> #[ 1 ]) } asDictionary
		         after: { ('src/timestamp.st' -> #[ 2 ]) } asDictionary.
	files result ""The bytes 2 at src/timeStamp.st""
"
Class {
	#name : 'MCPPackageFiles',
	#superclass : 'Object',
	#instVars : [
		'before',
		'unchanged',
		'after'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'instance creation' }
MCPPackageFiles class >> before: filesBefore unchanged: filesUnchanged after: filesAfter [

	^ self new initializeBefore: filesBefore unchanged: filesUnchanged after: filesAfter
]

{ #category : 'accessing' }
MCPPackageFiles >> after [

	^ after
]

{ #category : 'accessing' }
MCPPackageFiles >> before [

	^ before
]

{ #category : 'private' }
MCPPackageFiles >> files: files named: names [

	| renamed |
	renamed := Dictionary new.
	files keysAndValuesDo: [ :path :bytes | renamed at: (names at: path ifAbsent: [ path ]) put: bytes ].
	^ renamed
]

{ #category : 'private' }
MCPPackageFiles >> formerNames [
	"By the path the writer gives a file, the one the same file had. A method renamed on a disk that ignores case keeps its file under the old name, and other versions of the format named some files otherwise."

	| missing names |
	names := Dictionary new.
	missing := before keys reject: [ :each | unchanged includesKey: each ].
	missing ifEmpty: [ ^ names ].
	unchanged keysDo: [ :path |
			(before includesKey: path) ifFalse: [
				missing detect: [ :each | self isFile: path theFormer: each ] ifFound: [ :former | names at: path put: former ] ] ].
	^ names
]

{ #category : 'initialization' }
MCPPackageFiles >> initializeBefore: filesBefore unchanged: filesUnchanged after: filesAfter [

	before := filesBefore.
	unchanged := filesUnchanged.
	after := filesAfter
]

{ #category : 'private' }
MCPPackageFiles >> isFile: aPath theFormer: anotherPath [
	"Line ends do not count: the writer has its own."

	(aPath sameAs: anotherPath) ifTrue: [ ^ true ].
	^ (aPath copyUpToLast: $/) = (anotherPath copyUpToLast: $/) and: [
		  ((unchanged at: aPath) copyWithout: 13) = ((before at: anotherPath) copyWithout: 13) ]
]

{ #category : 'accessing' }
MCPPackageFiles >> result [
	"The files the package is to have, by path."

	| names result written rewritten |
	names := self formerNames.
	rewritten := self files: unchanged named: names.
	written := self files: after named: names.
	result := Dictionary new.
	(before keys asSet
		 addAll: rewritten keys;
		 addAll: written keys;
		 yourself) do: [ :path |
			| bytes |
			bytes := written at: path ifAbsent: [ nil ].
			bytes = (rewritten at: path ifAbsent: [ nil ]) ifTrue: [ bytes := before at: path ifAbsent: [ nil ] ].
			bytes ifNotNil: [ result at: path put: bytes ] ].
	^ result
]

{ #category : 'accessing' }
MCPPackageFiles >> unchanged [

	^ unchanged
]
