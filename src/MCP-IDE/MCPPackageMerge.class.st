"
What an export writes of one package when the files may have changed since the image was built.

Each side is a dictionary of Monticello definitions by what they define, as MCPTakeHeadCommand>>definitionsOf: answers it: what the image holds, what the commit the image was built from holds, and what the files hold. The last one, known, is what the image last knew the files to hold; the base stands for it until the first export.

The image changed a definition that it holds otherwise than the base or than it knew the files to. The files keep every other one, so a definition that only the files changed stays as they have it. A definition that both changed is in overwrittenKeys: writing the image's would undo the files'.

	merge := MCPPackageMerge image: inImage base: inBase files: inFiles known: nil.
	merge overwrittenKeys ifEmpty: [ merge mergedDefinitions ]
"
Class {
	#name : 'MCPPackageMerge',
	#superclass : 'Object',
	#instVars : [
		'inImage',
		'inBase',
		'inFiles',
		'known',
		'changedKeys'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'instance creation' }
MCPPackageMerge class >> image: inImage base: inBase files: inFiles known: knownOrNil [
	"known is nil when the image has not exported the package yet: it then knows the files as the base has them."

	^ self new
		  initializeImage: inImage
		  base: inBase
		  files: inFiles
		  known: knownOrNil
]

{ #category : 'accessing' }
MCPPackageMerge >> acceptedDefinitions [
	"What the image knows the files to hold once its changes are to be written whatever the files hold: the files' definition of what it changed, and its own of the rest."

	^ self definitions: inImage takingChangedFrom: inFiles
]

{ #category : 'accessing' }
MCPPackageMerge >> changedKeys [
	"What the image changed and the files hold otherwise."

	^ changedKeys ifNil: [
			  changedKeys := (inImage keys asSet
				                  addAll: inFiles keys;
				                  yourself) select: [ :key |
					                 (self is: key in: inImage asIn: inFiles) not and: [
						                 ((self is: key in: inImage asIn: inBase) and: [ self is: key in: inImage asIn: known ]) not ] ] ]
]

{ #category : 'accessing' }
MCPPackageMerge >> definitionAt: aKey [
	"The image's, or the files' for one the image removed."

	^ inImage at: aKey ifAbsent: [ inFiles at: aKey ]
]

{ #category : 'private' }
MCPPackageMerge >> definitions: definitions takingChangedFrom: others [

	| merged |
	merged := definitions copy.
	self changedKeys do: [ :key |
		others at: key ifPresent: [ :definition | merged at: key put: definition ] ifAbsent: [ merged removeKey: key ifAbsent: [ ] ] ].
	^ merged values
]

{ #category : 'accessing' }
MCPPackageMerge >> fileDefinitions [

	^ inFiles
]

{ #category : 'accessing' }
MCPPackageMerge >> imageDefinitions [

	^ inImage
]

{ #category : 'initialization' }
MCPPackageMerge >> initializeImage: imageDefinitions base: baseDefinitions files: fileDefinitions known: knownOrNil [

	inImage := imageDefinitions.
	inBase := baseDefinitions.
	inFiles := fileDefinitions.
	known := knownOrNil ifNil: [ baseDefinitions ]
]

{ #category : 'private' }
MCPPackageMerge >> is: aKey in: definitions asIn: others [
	"Holding nothing under a key is a way to hold it."

	^ (definitions at: aKey ifAbsent: [ nil ]) = (others at: aKey ifAbsent: [ nil ])
]

{ #category : 'testing' }
MCPPackageMerge >> isEmpty [
	"Whether the image has nothing to write."

	^ self changedKeys isEmpty
]

{ #category : 'accessing' }
MCPPackageMerge >> knownDefinitions [

	^ known
]

{ #category : 'accessing' }
MCPPackageMerge >> mergedDefinitions [
	"What the files are to hold: what they hold now, with what the image changed."

	^ self definitions: inFiles takingChangedFrom: inImage
]

{ #category : 'accessing' }
MCPPackageMerge >> overwrittenKeys [
	"Those of changedKeys that the files changed too: they hold them neither as the base does nor as the image knew them to."

	^ self changedKeys reject: [ :key | (self is: key in: inFiles asIn: inBase) or: [ self is: key in: inFiles asIn: known ] ]
]

{ #category : 'accessing' }
MCPPackageMerge >> restoredKeys [
	"Those of changedKeys that the image wrote and that the files hold again as the base does. Either the export was taken out of the files, or a commit undid it: the files alone do not say which."

	^ self changedKeys select: [ :key |
			  (self is: key in: inImage asIn: known) and: [
				  (self is: key in: inFiles asIn: inBase) and: [ (self is: key in: inFiles asIn: known) not ] ] ]
]
