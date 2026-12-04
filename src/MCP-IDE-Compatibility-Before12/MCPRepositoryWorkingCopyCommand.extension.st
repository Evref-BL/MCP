Extension { #name : 'MCPRepositoryWorkingCopyCommand' }

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPRepositoryWorkingCopyCommand >> fileOut: aVersion in: aRepository through: aWriterClass [
	"Before Pharo 12 the image writes Tonel 1, and Pharo 10 knows no other version. A Tonel checkout holding Tonel 3, which later versions write, is written in Tonel 3, or every file of the package would change."

	(aWriterClass id = #tonel and: [ self holdsTonel3: aRepository ]) ifFalse: [
		^ aWriterClass forInternalStoreFileOut: aVersion on: aRepository ].
	(MCPTonelWriterV3 on: (self repositorySourceDirectoryFor: aRepository)) writeVersion: aVersion
]

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPRepositoryWorkingCopyCommand >> holdsTonel3: aRepository [
	"Whether a class definition of the checkout names its package, as Tonel 3 does and earlier versions do not. One is enough: a checkout is written in one version."

	(self repositorySourceDirectoryFor: aRepository) directories do: [ :each |
		each files
			detect: [ :file | file basename endsWith: '.class.st' ]
			ifFound: [ :file | ^ self tonelClassFileNamesItsPackage: file ] ].
	^ false
]

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPRepositoryWorkingCopyCommand >> tonelClassFileNamesItsPackage: aFileReference [
	"Tonel writes the keys of a class definition one to a line, after the class comment."

	| inDefinition |
	inDefinition := false.
	aFileReference readStreamDo: [ :stream |
		[ stream atEnd ] whileFalse: [
			| line |
			line := stream nextLine.
			inDefinition
				ifTrue: [
					line = '}' ifTrue: [ ^ false ].
					(line trimLeft beginsWith: '#package :') ifTrue: [ ^ true ] ]
				ifFalse: [ inDefinition := (line beginsWith: 'Class {') or: [ line beginsWith: 'Trait {' ] ] ] ].
	^ false
]
