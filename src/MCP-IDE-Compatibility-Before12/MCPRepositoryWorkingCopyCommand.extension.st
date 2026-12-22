Extension { #name : 'MCPRepositoryWorkingCopyCommand' }

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPRepositoryWorkingCopyCommand >> fileOut: aVersion in: aRepository through: aWriterClass [
	"Before Pharo 12 the image writes Tonel 1, and Pharo 9 and 10 know no other version. A Tonel checkout holding Tonel 3, which later versions write, is written in Tonel 3, or every file of the package would change."

	(aWriterClass id = #tonel and: [ self holdsTonel3: aRepository ]) ifFalse: [
		^ aWriterClass forInternalStoreFileOut: aVersion on: aRepository ].
	(MCPTonelWriterV3 on: (self repositorySourceDirectoryFor: aRepository)) writeVersion: aVersion
]

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPRepositoryWorkingCopyCommand >> holdsTonel3: aRepository [
	"Whether a package of the checkout holds Tonel 3, in which a class definition names its package. A package is written in one version, so one of its class files says which. A checkout an older Pharo wrote a package of in Tonel 1 holds both, and Tonel 3 wins: Pharo 12 and later write it anyway."

	^ (self repositorySourceDirectoryFor: aRepository) directories anySatisfy: [ :each |
		  each files
			  detect: [ :file | file basename endsWith: '.class.st' ]
			  ifFound: [ :file | self tonelClassFileNamesItsPackage: file ]
			  ifNone: [ false ] ]
]

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPRepositoryWorkingCopyCommand >> skipTonelCommentIn: aStream [
	"A Tonel comment is a quoted string, in which a quote is doubled."

	aStream skipSeparators.
	aStream peek = $" ifFalse: [ ^ self ].
	aStream next.
	[ aStream atEnd ] whileFalse: [
		aStream next = $" ifTrue: [
			aStream peek = $" ifFalse: [ ^ self ].
			aStream next ] ]
]

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPRepositoryWorkingCopyCommand >> tonelClassFileNamesItsPackage: aFileReference [
	"Tonel writes a class file as its comment, if any, then the keys of its definition one to a line. The comment is a quoted string, in which a quote is doubled."

	| inDefinition stream |
	stream := aFileReference contents readStream.
	self skipTonelCommentIn: stream.
	inDefinition := false.
	[ stream atEnd ] whileFalse: [
		| line |
		line := stream nextLine.
		inDefinition
			ifTrue: [
				line = '}' ifTrue: [ ^ false ].
				(line trimLeft beginsWith: '#package :') ifTrue: [ ^ true ] ]
			ifFalse: [ inDefinition := (line beginsWith: 'Class {') or: [ line beginsWith: 'Trait {' ] ] ].
	^ false
]
