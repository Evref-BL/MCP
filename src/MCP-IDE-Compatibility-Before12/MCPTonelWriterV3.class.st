"
Writes Tonel 3, which Pharo writes from version 12 on, in an image that writes only older versions. Tonel 3 writes the definitions' names as strings, where Tonel 1 writes symbols, and names each class's package and tag beside its category. A checkout that holds Tonel 3, maintained on later Pharo versions, keeps it when a package is written from this image.
"
Class {
	#name : 'MCPTonelWriterV3',
	#superclass : 'TonelWriter',
	#category : 'MCP-IDE-Compatibility-Before12',
	#package : 'MCP-IDE-Compatibility-Before12'
}

{ #category : 'accessing' }
MCPTonelWriterV3 class >> formatVersion [

	^ '3.0'
]

{ #category : 'instance creation' }
MCPTonelWriterV3 class >> new [
	"Pharo 11's TonelWriter answers an instance of its default version instead."

	^ self basicNew initialize
]

{ #category : 'private - writing' }
MCPTonelWriterV3 >> methodDefinitionOf: aMethodDefinition [

	^ self toSTON: (OrderedDictionary new
			   at: #category put: aMethodDefinition category asString;
			   yourself)
]

{ #category : 'private - writing' }
MCPTonelWriterV3 >> namesOf: variableDefinitions [

	^ variableDefinitions collect: [ :each | each name asString ] as: Array
]

{ #category : 'private - writing' }
MCPTonelWriterV3 >> putPackageOf: aClassDefinition in: definition [
	"The category, which earlier versions read, then the package and the tag. A class filed in the package itself has no tag; any other's tag is its category past the package name and a dash."

	| category prefix |
	category := aClassDefinition category asString.
	prefix := packageDir asString , '-'.
	definition
		at: #category put: category;
		at: #package put: packageDir asString.
	(category beginsWith: prefix) ifTrue: [ definition at: #tag put: (category allButFirst: prefix size) ]
]

{ #category : 'private - writing' }
MCPTonelWriterV3 >> typeClassDefinitionOf: aClassDefinition [

	| definition variables |
	definition := OrderedDictionary new.
	definition
		at: #name put: aClassDefinition className asString;
		at: #superclass put: aClassDefinition superclassName asString.
	aClassDefinition type = #normal ifFalse: [ definition at: #type put: aClassDefinition type asString ].
	aClassDefinition hasTraitComposition ifTrue: [ definition at: #traits put: aClassDefinition traitCompositionString ].
	aClassDefinition hasClassTraitComposition ifTrue: [
		definition at: #classTraits put: aClassDefinition classTraitCompositionString ].
	variables := aClassDefinition variables.
	(variables select: #isInstanceVariable) ifNotEmpty: [ :each | definition at: #instVars put: (self namesOf: each) ].
	(variables select: #isClassVariable) ifNotEmpty: [ :each | definition at: #classVars put: (self namesOf: each) ].
	(variables select: #isPoolImport) ifNotEmpty: [ :each | definition at: #pools put: (self namesOf: each) ].
	(variables select: #isClassInstanceVariable) ifNotEmpty: [ :each | definition at: #classInstVars put: (self namesOf: each) ].
	self putPackageOf: aClassDefinition in: definition.
	^ self toSTON: definition
]

{ #category : 'private - writing' }
MCPTonelWriterV3 >> typeTraitDefinitionOf: aClassDefinition [

	| definition variables |
	definition := OrderedDictionary new.
	definition at: #name put: aClassDefinition className asString.
	variables := aClassDefinition variables ifNil: [ #(  ) ].
	(variables select: #isInstanceVariable) ifNotEmpty: [ :each | definition at: #instVars put: (self namesOf: each) ].
	(variables select: #isClassInstanceVariable) ifNotEmpty: [ :each | definition at: #classInstVars put: (self namesOf: each) ].
	aClassDefinition hasTraitComposition ifTrue: [ definition at: #traits put: aClassDefinition traitCompositionString ].
	aClassDefinition hasClassTraitComposition ifTrue: [
		definition at: #classTraits put: aClassDefinition classTraitCompositionString ].
	self putPackageOf: aClassDefinition in: definition.
	^ self toSTON: definition
]

{ #category : 'private - writing' }
MCPTonelWriterV3 >> writeExtensionMethods: methods className: className [
	"Of two methods with one selector, the class side's comes first, as Pharo 12 writes them."

	self fileUtils writeStreamFor: className , '.extension.st' in: self packageDir do: [ :file |
		file << 'Extension ' << (self toSTON: (Dictionary new
				  at: #name put: className asString;
				  yourself)) << self newLine.
		(methods sorted: [ :a :b | a selector < b selector or: [ a selector = b selector and: [ a classIsMeta ] ] ]) do: [ :each |
			self writeMethodDefinition: each on: file ] ]
]

{ #category : 'private - writing' }
MCPTonelWriterV3 >> writePackage: aDefinition [
	"The package directory is written afresh, as Tonel always writes it."

	packageDir := self obtainPackageDir: aDefinition.
	(self fileUtils directoryExists: self packageDir) ifTrue: [ self fileUtils deleteAll: self packageDir ].
	self fileUtils ensureDirectoryExists: self packageDir.
	self fileUtils writeStreamFor: 'package.st' in: self packageDir do: [ :file |
		file << 'Package ' << (self toSTON: (Dictionary new
				  at: #name put: packageDir asString;
				  yourself)) << self newLine ]
]
