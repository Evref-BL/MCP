"
A lost change to the definition of one class or trait. Its states are Epicea's class definitions, compared with the image's definitions on both sides, and installed the way Epicea installs a recorded one, so a definition reads back in the syntax this Pharo recorded it in.

A definition names other classes: its superclass, its traits, the classes of its slots. Epicea logs nothing for a class when one of those is renamed. The saved state names those classes as they were at the save, the target state as they are named last:

	RootA << #Sub		""the saved state""
	RootNew << #Sub		""the target state, once a lost session renamed RootA to RootNew""

While the renamings are restored one after the other, the image names some of them the first way and the others the last way, so I compare the saved state under the names the image gives them now.

The class side of a trait has a definition of its own in the log. Before Pharo 15, Epicea installs only the instance side of a trait, so I install the class side myself when it differs.
"
Class {
	#name : 'MCPLostClassChange',
	#superclass : 'MCPLostChange',
	#category : 'MCP-IDE-Queries',
	#package : 'MCP-IDE',
	#tag : 'Queries'
}

{ #category : 'accessing' }
MCPLostClassChange class >> classNamesIn: aClassDefinition [
	"The names of the classes that aClassDefinition names on either side, each once. It is read as code, so that a slot, a shared variable or a package is not taken for a class."

	| names |
	names := OrderedCollection new.
	{
		aClassDefinition definition.
		aClassDefinition classSide definition } do: [ :each |
			(OCParser parseExpression: each onError: [ :message :errorPosition | nil ]) ifNotNil: [ :node |
				node allChildren select: [ :child | child isVariable ] thenDo: [ :child | names addIfNotPresent: child name asString ] ] ].
	^ names
]

{ #category : 'comparing' }
MCPLostClassChange class >> definition: aClassDefinition becomesTheSameAs: anotherClassDefinition [
	"Whether a change from aClassDefinition to anotherClassDefinition, as Epicea recorded them, leaves the class as it was."

	^ (self source: anotherClassDefinition definition keepingPackageOf: aClassDefinition definition) = aClassDefinition definition
		  and: [
		  self sourceOfClassSide: aClassDefinition classSide definition saysTheSameAs: anotherClassDefinition classSide definition ]
]

{ #category : 'comparing' }
MCPLostClassChange class >> definition: aClassDefinition readsAs: anotherClassDefinition [
	"Whether both, as Epicea recorded them, are the same text on both sides."

	^ aClassDefinition definition = anotherClassDefinition definition and: [
		  aClassDefinition classSide definition = anotherClassDefinition classSide definition ]
]

{ #category : 'renaming' }
MCPLostClassChange class >> giveNamesTo: aClassDefinition from: aBlock [
	"Have aClassDefinition name itself and each class by the name that aBlock answers for it. The definition comes from an entry read for one change alone, so it is changed in place."

	| newName oldName |
	{
		aClassDefinition.
		aClassDefinition classSide } do: [ :each | each definitionSource: (self source: each definitionSource naming: aBlock) ].
	aClassDefinition superclassName ifNotNil: [ :superclassName |
		aClassDefinition superclassName: (aBlock value: superclassName asString) asSymbol ].
	oldName := aClassDefinition name asString.
	newName := aBlock value: oldName.
	oldName = newName ifTrue: [ ^ self ].
	aClassDefinition
		name: newName asSymbol;
		definitionSource: (aClassDefinition definitionSource copyReplaceTokens: '#' , oldName with: '#' , newName)
]

{ #category : 'packaging' }
MCPLostClassChange class >> keepPackageOf: aClassDefinition in: anotherClassDefinition [
	"A change made anotherClassDefinition of aClassDefinition. The definition comes from an entry read for one change alone, so it is changed in place."

	| source |
	source := self source: anotherClassDefinition definitionSource keepingPackageOf: aClassDefinition definitionSource.
	source = anotherClassDefinition definitionSource ifTrue: [ ^ self ].
	anotherClassDefinition
		definitionSource: source;
		package: aClassDefinition package
]

{ #category : 'packaging' }
MCPLostClassChange class >> noPackage [
	"How the definition of a class ends when no package has the class."

	^ 'package: ''_UnpackagedPackage'''
]

{ #category : 'packaging' }
MCPLostClassChange class >> source: aString keepingPackageOf: anotherString [
	"aString, the definition a change gave to a class, anotherString the one before it. A class that Pharo 13 is building again keeps its package, and its tag, which comes just before."

	| start |
	(self source: aString leavesPackageOf: anotherString) ifFalse: [ ^ aString ].
	start := anotherString findString: String tab , 'tag: '''.
	start = 0 ifTrue: [ start := anotherString findString: String tab , 'package: ''' ].
	^ aString copyReplaceAll: self noPackage with: (anotherString allButFirst: start)
]

{ #category : 'packaging' }
MCPLostClassChange class >> source: aString leavesPackageOf: anotherString [
	"Whether a change gave a class the definition aString, in no package, when anotherString, the one before it, names one. Pharo 13 logs so a class that it is building again, and nobody moved it."

	^ (aString includesSubstring: self noPackage) and: [ (anotherString includesSubstring: self noPackage) not ]
]

{ #category : 'renaming' }
MCPLostClassChange class >> source: aString naming: aBlock [
	"aString, a definition, with each class it names under the name that aBlock answers for it. Read as code, so that a slot, a shared variable or a package of that name keeps it."

	| next variables |
	variables := (OCParser parseExpression: aString onError: [ :message :errorPosition | ^ aString ]) allChildren
		             select: [ :each | each isVariable ]
		             thenCollect: [ :each | each start -> each name asString ].
	next := 1.
	^ String streamContents: [ :stream |
			  (variables asSet asSortedCollection: [ :first :second | first key < second key ]) do: [ :each |
					  stream << (aString copyFrom: next to: each key - 1) << (aBlock value: each value).
					  next := each key + each value size ].
			  stream << (aString copyFrom: next to: aString size) ]
]

{ #category : 'comparing' }
MCPLostClassChange class >> sourceOfClassSide: aString saysTheSameAs: anotherString [
	"Pharo writes that a class side has no slots, but not below a class that uses a trait: the text changes when a superclass gets one, and the class does not."

	^ (self withoutEmptySlots: aString) = (self withoutEmptySlots: anotherString)
]

{ #category : 'comparing' }
MCPLostClassChange class >> withoutEmptySlots: aString [

	^ (aString copyReplaceAll: 'slots: {}' with: '') trimRight: [ :each | each isSeparator or: [ each = $; ] ]
]

{ #category : 'restoring' }
MCPLostClassChange >> addDefinitionTo: classChangesByName [

	targetState ifNotNil: [ classChangesByName at: affectedClassName put: self ]
]

{ #category : 'converting' }
MCPLostClassChange >> addTargetTo: aDictionary [
	"The class side shows only where it is what differs from the image, as a class-side slot: elsewhere it says nothing the instance side does not."

	targetState ifNil: [ ^ self ].
	aDictionary at: #definition put: targetState definition.
	self
		imageClassIfPresent: [ :class |
			(self hasTargetClassSide: class) ifFalse: [ aDictionary at: #classSideDefinition put: targetState classSide definition ] ]
		ifAbsent: [ ]
]

{ #category : 'restoring' }
MCPLostClassChange >> addition [

	^ targetState isTrait
		  ifTrue: [ EpTraitAddition trait: targetState ]
		  ifFalse: [ EpClassAddition class: targetState ]
]

{ #category : 'accessing' }
MCPLostClassChange >> affectedClassName [
	"A class that the lost sessions removed before another one took its name goes by that name, the one the image has it under, and not by the one it is set aside as."

	^ (self isRemoval and: [ self isOfARenamedClass and: [ renamedClass isSetAside ] ])
		  ifTrue: [ renamedClass savedName ]
		  ifFalse: [ super affectedClassName ]
]

{ #category : 'testing' }
MCPLostClassChange >> bringsAClass [

	^ targetState isNotNil and: [ self isOfARenamedClass or: [ self isAddition ] ]
]

{ #category : 'accessing' }
MCPLostClassChange >> changeDescription [

	^ String streamContents: [ :stream |
			  stream
				  << self kindName;
				  space.
			  targetState ifNil: [ stream << 'removed' ] ifNotNil: [
					  self hasNewName
						  ifTrue: [ stream << 'renamed from ' << renamedClass savedName ]
						  ifFalse: [
								  stream << (self isAddition
									   ifTrue: [ 'added' ]
									   ifFalse: [ 'modified' ]) ] ] ]
]

{ #category : 'testing' }
MCPLostClassChange >> hasNewName [

	^ self isOfARenamedClass and: [ renamedClass savedName ~= affectedClassName ]
]

{ #category : 'testing' }
MCPLostClassChange >> hasTargetClassSide: aClass [

	^ self class sourceOfClassSide: aClass classSide definitionString saysTheSameAs: targetState classSide definition
]

{ #category : 'testing' }
MCPLostClassChange >> imageHolds: aClassDefinition [
	"Both sides count: a class-side slot is part of the definition restoring installs."

	^ self
		  imageClassIfPresent: [ :class |
				  aClassDefinition isNotNil and: [
						  class definitionString = aClassDefinition definition and: [
							  self class sourceOfClassSide: class classSide definitionString saysTheSameAs: aClassDefinition classSide definition ] ] ]
		  ifAbsent: [ aClassDefinition isNil ]
]

{ #category : 'testing' }
MCPLostClassChange >> imageHoldsSavedState [
	"Restoring the renaming of a class changes the definitions that name it, and its own, and nothing else in them."

	super imageHoldsSavedState ifTrue: [ ^ true ].
	(savedState isNil or: [ renamedClasses isEmpty ]) ifTrue: [ ^ false ].
	^ self
		  imageClassIfPresent: [ :class |
				  class definitionString
				  = ((self withImageNames: savedState definition) copyReplaceTokens: '#' , savedState name with: '#' , class name) and: [
						  self class
							  sourceOfClassSide: class classSide definitionString
							  saysTheSameAs: (self withImageNames: savedState classSide definition) ] ]
		  ifAbsent: [ false ]
]

{ #category : 'testing' }
MCPLostClassChange >> imageLacksNeededClass [

	self isAddition ifFalse: [ ^ super imageLacksNeededClass ].
	^ self neededClassName isNotNil and: [ (renamedClasses imageClassNamed: self neededClassName) isNil ]
]

{ #category : 'converting' }
MCPLostClassChange >> imageVersionIfPresent: presentBlock ifAbsent: absentBlock [

	^ self imageClassIfPresent: [ :class | presentBlock value: class definitionString ] ifAbsent: absentBlock
]

{ #category : 'testing' }
MCPLostClassChange >> isAddition [
	"Whether a lost session added the class: it was not there at the save."

	^ knowsSavedState and: [ savedState isNil ]
]

{ #category : 'testing' }
MCPLostClassChange >> isInImage [
	"A definition that reads the same means another class when it names one whose name the image still gives to a class that the lost sessions renamed."

	super isInImage ifFalse: [ ^ false ].
	(targetState isNil or: [ renamedClasses isEmpty ]) ifTrue: [ ^ true ].
	^ (self class classNamesIn: targetState) noneSatisfy: [ :each | renamedClasses isLeavingName: each ]
]

{ #category : 'testing' }
MCPLostClassChange >> isOf: aRenamedClass [
	"Whether the change is to that class, one the lost sessions renamed."

	^ renamedClass == aRenamedClass
]

{ #category : 'testing' }
MCPLostClassChange >> isRemoval [

	^ targetState isNil
]

{ #category : 'accessing' }
MCPLostClassChange >> kindName [
	"What the element is, from a definition the changes recorded."

	^ ({
		   targetState.
		   savedState } detect: [ :each | each isNotNil ] ifFound: [ :definition | definition isTrait ] ifNone: [ false ])
		  ifTrue: [ 'trait' ]
		  ifFalse: [ 'class' ]
]

{ #category : 'restoring' }
MCPLostClassChange >> modificationOf: aClass [

	^ targetState isTrait
		  ifTrue: [ EpTraitModification oldTrait: aClass newTrait: targetState ]
		  ifFalse: [ EpClassModification oldClass: aClass newClass: targetState ]
]

{ #category : 'restoring' }
MCPLostClassChange >> neededClassName [
	"A class added needs its superclass, and one that was there itself."

	self isAddition ifFalse: [ ^ super neededClassName ].
	(targetState isNil or: [ targetState isTrait or: [ targetState superclassName isNil ] ]) ifTrue: [ ^ nil ].
	^ targetState superclassName asString
]

{ #category : 'restoring' }
MCPLostClassChange >> neededPackageName [
	"The package a class is added to is not its superclass's."

	^ self isAddition ifFalse: [ packageName ]
]

{ #category : 'updating' }
MCPLostClassChange >> referToClassNamed: aClassName insteadOf: anotherClassName [
	"A lost session renamed a class that the definition may name."

	targetState ifNotNil: [ self rename: anotherClassName to: aClassName in: targetState ]
]

{ #category : 'restoring' }
MCPLostClassChange >> removeClassIfImpossible: aBlock [
	"The lost sessions did away with its subclasses before, but the image may still have them, as when the removal is restored alone. Pharo would leave them below an obsolete class."

	self
		imageClassIfPresent: [ :class |
				class subclasses ifEmpty: [ class removeFromSystem ] ifNotEmpty: [ :subclasses |
						aBlock value: (String streamContents: [ :stream |
									 stream << 'The image has subclasses of it: '
									 << (MCPCommandError joinedNames: (subclasses collect: [ :each | each name ] as: Array) sorted) << '.' ]) ] ]
		ifAbsent: [ ]
]

{ #category : 'private - renaming' }
MCPLostClassChange >> rename: aClassName to: anotherClassName in: aClassDefinition [
	"The definition comes from an entry read for this change alone, so it is changed in place."

	{
		aClassDefinition.
		aClassDefinition classSide } do: [ :each |
		each definitionSource: (self source: each definitionSource renaming: aClassName to: anotherClassName) ].
	aClassDefinition superclassName = aClassName ifTrue: [ aClassDefinition superclassName: anotherClassName asSymbol ]
]

{ #category : 'restoring' }
MCPLostClassChange >> restoreClassSide [
	"Before Pharo 15, Epicea installs the instance side alone of a trait."

	self
		imageClassIfPresent: [ :class |
		(self hasTargetClassSide: class) ifFalse: [ self installDefinition: targetState classSide definitionSource ] ]
		ifAbsent: [ ]
]

{ #category : 'restoring' }
MCPLostClassChange >> restoreDepthAmong: classChangesByName [
	"A superclass defined among the changes installs before its subclasses. A removal goes the other way: the deepest class first, as the image has it."

	targetState ifNil: [ ^ self imageClassIfPresent: [ :class | class allSuperclasses size negated ] ifAbsent: [ 0 ] ].
	^ (self superclassChangesAmong: classChangesByName) size
]

{ #category : 'restoring' }
MCPLostClassChange >> restoreIfImpossible: aBlock [
	"A definition installs through the Epicea change that would have recorded it: an addition, which brings the class comment along, for a class the image lacks, a modification for one it has."

	targetState ifNil: [ ^ self removeClassIfImpossible: aBlock ].
	self restoreNames.
	self imageClassIfPresent: [ :class | self isInImage ifFalse: [ (self modificationOf: class) applyCodeChange ] ] ifAbsent: [
			(self superclassIsInImage or: [ targetState isTrait ]) ifFalse: [
					^ aBlock value:
						  (String streamContents: [ :stream | stream << 'Its superclass ' << targetState superclassName << ' is not in the image.' ]) ].
			self addition applyCodeChange ].
	self restoreClassSide
]

{ #category : 'restoring' }
MCPLostClassChange >> restoreNames [
	"The class's own name and those its definition holds mean the classes the lost sessions left with them, so those classes have them first."

	renamedClasses isEmpty ifTrue: [ ^ self ].
	(self class classNamesIn: targetState) , { affectedClassName } do: [ :each | renamedClasses restoreName: each ]
]

{ #category : 'restoring' }
MCPLostClassChange >> restorePhase [

	targetState ifNil: [ ^ 6 ].
	^ targetState isTrait
		  ifTrue: [ 1 ]
		  ifFalse: [ 2 ]
]

{ #category : 'private - renaming' }
MCPLostClassChange >> source: aString renaming: aClassName to: anotherClassName [

	^ (aString includesSubstring: aClassName)
		  ifTrue: [
				  self class source: aString naming: [ :name |
						  name = aClassName
							  ifTrue: [ anotherClassName ]
							  ifFalse: [ name ] ] ]
		  ifFalse: [ aString ]
]

{ #category : 'restoring' }
MCPLostClassChange >> superclassChangeAmong: classChangesByName [
	"The change to the superclass that the last definition names, nil when it has none there."

	^ classChangesByName at: targetState superclassName asString ifAbsent: [ nil ]
]

{ #category : 'restoring' }
MCPLostClassChange >> superclassChangesAmong: classChangesByName [
	"The changes to the superclass that the last definition names, to the superclass of that one, and so on. Two sessions may each have put one class below the other, so each class counts once."

	| change superclassChanges |
	superclassChanges := IdentitySet new.
	change := self superclassChangeAmong: classChangesByName.
	[ change isNil or: [ change == self or: [ superclassChanges includes: change ] ] ] whileFalse: [
			superclassChanges add: change.
			change := change superclassChangeAmong: classChangesByName ].
	^ superclassChanges
]

{ #category : 'testing' }
MCPLostClassChange >> superclassIsInImage [

	^ self class environment includesKey: targetState superclassName asSymbol
]

{ #category : 'initialization' }
MCPLostClassChange >> undoRenamings: someAssociations [
	"The change that gave the saved state was logged after these renamings of its session, old name -> new name. Its definition names the classes as they were by then, and names them as at the save from now on."

	savedState ifNotNil: [ someAssociations reverseDo: [ :each | self rename: each value to: each key in: savedState ] ]
]

{ #category : 'private - renaming' }
MCPLostClassChange >> withImageNames: aString [
	"aString, a definition as it was at the save, with each class it names under the name the image gives it now."

	^ self class source: aString naming: [ :each | renamedClasses imageNameOf: each ]
]
