"
I know which code changed while a block ran and did not change back. A test can compile a method in a class of the project and leave it there, and the next export writes it. So test_run names what I find in the packages of a repository.

I listen to what Pharo announces, and keep how each class and method was before its first change. When nothing changes, I do nothing. A class that was removed and made again counts as changed. I do not see a class that only moved to another package or tag, nor what other processes change once the block ended.

	| changes |
	changes := MCPChangesLeftBehind new.
	changes recordDuring: [ MyClass compile: 'left ^ 1' classified: 'accessing' ].
	changes warnings
"
Class {
	#name : 'MCPChangesLeftBehind',
	#superclass : 'Object',
	#instVars : [
		'classes',
		'comments',
		'definitions',
		'methods',
		'packageNames',
		'protocols'
	],
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'private' }
MCPChangesLeftBehind >> behaviorAt: aKey [
	"The class or class side of the method at aKey. Nil when there is none, or another one than before, which is a change of the class."

	| class |
	class := self classNamed: aKey first.
	(classes at: aKey first ifAbsent: [ class ]) == class ifFalse: [ ^ nil ].
	^ class ifNotNil: [
			  aKey second
				  ifTrue: [ class classSide ]
				  ifFalse: [ class ] ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> changeOfClassNamed: aName in: managed [
	"Nil when the class is as it was, or in no package an export writes."

	| before now packageName |
	now := self classNamed: aName.
	before := classes at: aName ifAbsent: [ now ].
	(before == now and: [ now isNil or: [ self isDefinedAsBefore: now ] ]) ifTrue: [ ^ nil ].
	packageName := now ifNil: [ packageNames at: aName ifAbsent: [ '' ] ] ifNotNil: [ now package name asString ].
	(managed includes: packageName) ifFalse: [ ^ nil ].
	^ self textForChangeOf: aName from: before to: now
]

{ #category : 'private' }
MCPChangesLeftBehind >> changeOfMethodAt: aKey in: managed [
	"Nil when the method is as it was, or in no package an export writes."

	| before class now protocolBefore protocolNow |
	class := (self behaviorAt: aKey) ifNil: [ ^ nil ].
	now := self ownMethod: (class compiledMethodAt: aKey last ifAbsent: [ nil ]).
	before := methods at: aKey ifAbsent: [ now ].
	protocolNow := self protocolNameOf: now.
	protocolBefore := protocols at: aKey ifAbsent: [ protocolNow ].
	(self
		 is: before
		 in: protocolBefore
		 theSameAs: now
		 in: protocolNow) ifTrue: [ ^ nil ].
	(managed includesAny: {
			 (self packageNameOf: before in: protocolBefore of: class).
			 (self packageNameOf: now in: protocolNow of: class) }) ifFalse: [ ^ nil ].
	^ self
		  textForChangeOf: ('{1}>>#{2}' format: {
					   class name.
					   aKey last })
		  from: before
		  to: now
]

{ #category : 'reporting' }
MCPChangesLeftBehind >> changes [
	"One text for each class and method that is not as it was, in the packages a repository holds, the classes first."

	| classNames managed methodKeys |
	classNames := classes keys asSet
		              addAll: comments keys;
		              addAll: definitions keys;
		              yourself.
	methodKeys := methods keys asSet
		              addAll: protocols keys;
		              yourself.
	(classNames isEmpty and: [ methodKeys isEmpty ]) ifTrue: [ ^ #(  ) ].
	managed := self managedPackageNames.
	^ (self sortedTextsFrom: (classNames collect: [ :each | self changeOfClassNamed: each in: managed ]))
	  , (self sortedTextsFrom: (methodKeys collect: [ :each | self changeOfMethodAt: each in: managed ]))
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> classAdded: anAnnouncement [

	self isBuildingAClassAgain ifFalse: [ self noteClass: nil named: anAnnouncement classAdded name ]
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> classCommented: anAnnouncement [

	comments at: anAnnouncement classCommented name asString ifAbsentPut: [ anAnnouncement oldComment asString ]
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> classModified: anAnnouncement [

	| class |
	class := anAnnouncement oldClassDefinition.
	definitions at: class name asString ifAbsentPut: [ self definitionOf: class ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> classNamed: aName [
	"Nil when there is none."

	^ self class environment classOrTraitNamed: aName
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> classRemoved: anAnnouncement [
	"The class is obsolete by now, and before Pharo 12 it no longer knows its package."

	| class |
	class := anAnnouncement classRemoved.
	self notePackage: anAnnouncement packageAffected ofClassNamed: class originalName.
	self noteClass: class named: class originalName
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> classRenamed: anAnnouncement [

	| class |
	class := anAnnouncement classRenamed.
	self notePackage: class package ofClassNamed: anAnnouncement oldName.
	self noteClass: class named: anAnnouncement oldName.
	self noteClass: nil named: anAnnouncement newName
]

{ #category : 'private' }
MCPChangesLeftBehind >> definitionOf: aClass [
	"With its package, and with its class side, which older Pharo versions define apart."

	^ {
		  aClass definitionString.
		  aClass classSide definitionString }
]

{ #category : 'initialization' }
MCPChangesLeftBehind >> initialize [
	"Each holds what was there before the first change, by the name of the class, or by what keyOf: answers for a method. Nil is for what did not exist."

	super initialize.
	classes := Dictionary new.
	comments := Dictionary new.
	definitions := Dictionary new.
	methods := Dictionary new.
	packageNames := Dictionary new.
	protocols := Dictionary new
]

{ #category : 'private' }
MCPChangesLeftBehind >> is: aMethodOrNil in: aProtocolName theSameAs: anotherMethodOrNil in: anotherProtocolName [

	aMethodOrNil ifNil: [ ^ anotherMethodOrNil isNil ].
	anotherMethodOrNil ifNil: [ ^ false ].
	^ aProtocolName = anotherProtocolName and: [ aMethodOrNil sourceCode = anotherMethodOrNil sourceCode ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> isBuildingAClassAgain [
	"Pharo 12 and 13 announce a class as added also when they build it again, as for a new slot. The announcement comes in the process that builds, so that the installer is on its stack."

	^ (thisContext findContextSuchThat: [ :each | each receiver class == ShiftClassInstaller ])
		  ifNil: [ false ]
		  ifNotNil: [ :context | context receiver oldClass isNotNil ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> isDefinedAsBefore: aClass [

	| name |
	name := aClass name asString.
	^ (comments at: name ifPresent: [ :comment | comment = aClass mcpComment ] ifAbsent: [ true ]) and: [
		  definitions at: name ifPresent: [ :definition | definition = (self definitionOf: aClass) ] ifAbsent: [ true ] ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> keyOf: aMethod [
	"By name, since a class that is removed and made again is another object."

	| class |
	class := aMethod methodClass.
	^ {
		  class instanceSide name asString.
		  class isClassSide.
		  aMethod selector }
]

{ #category : 'private' }
MCPChangesLeftBehind >> managedPackageNames [
	"Those of the packages an export can write. A repository without a checkout, as an image lists the projects it was built with, has none."

	^ (IceRepository repositories select: [ :each | each mcpHasCheckout ])
		  flatCollect: [ :each | each workingCopy packageNames collect: [ :name | name asString ] ]
		  as: Set
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> methodAdded: anAnnouncement [

	self noteMethod: nil at: (self keyOf: anAnnouncement methodAdded)
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> methodModified: anAnnouncement [

	| key |
	key := self keyOf: anAnnouncement newMethod.
	self noteMethod: anAnnouncement oldMethod at: key.
	self noteProtocol: anAnnouncement oldProtocol at: key
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> methodRecategorized: anAnnouncement [
	"A method compiled into another protocol is announced here first, and is the new one already. So this notes the protocol alone."

	self noteProtocol: anAnnouncement oldProtocol at: (self keyOf: anAnnouncement methodRecategorized)
]

{ #category : 'event handling' }
MCPChangesLeftBehind >> methodRemoved: anAnnouncement [

	| key |
	key := self keyOf: anAnnouncement methodRemoved.
	self noteMethod: anAnnouncement methodRemoved at: key.
	self noteProtocol: anAnnouncement protocol at: key
]

{ #category : 'private - noting' }
MCPChangesLeftBehind >> noteClass: aClassOrNil named: aName [

	classes at: aName asString ifAbsentPut: [ aClassOrNil ]
]

{ #category : 'private - noting' }
MCPChangesLeftBehind >> noteMethod: aMethodOrNil at: aKey [

	methods at: aKey ifAbsentPut: [ self ownMethod: aMethodOrNil ]
]

{ #category : 'private - noting' }
MCPChangesLeftBehind >> notePackage: aPackageOrNil ofClassNamed: aName [

	aPackageOrNil ifNotNil: [ packageNames at: aName asString ifAbsentPut: [ aPackageOrNil name asString ] ]
]

{ #category : 'private - noting' }
MCPChangesLeftBehind >> noteProtocol: aProtocolOrNil at: aKey [
	"Before Pharo 12 a protocol is announced by its name."

	protocols at: aKey ifAbsentPut: [
			aProtocolOrNil ifNil: [ '' ] ifNotNil: [
					(aProtocolOrNil isString
						 ifTrue: [ aProtocolOrNil ]
						 ifFalse: [ aProtocolOrNil name ]) asString ] ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> ownMethod: aMethodOrNil [
	"Nil for a method that comes from a trait, since the trait's definition holds it."

	^ aMethodOrNil ifNotNil: [ aMethodOrNil isFromTrait ifFalse: [ aMethodOrNil ] ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> packageNameOf: aMethodOrNil in: aProtocolName of: aClass [
	"Nil without a method. The protocol says it, since before Pharo 12 a removed method no longer knows its package."

	aMethodOrNil ifNil: [ ^ nil ].
	^ (aProtocolName beginsWith: '*')
		  ifTrue: [ aProtocolName allButFirst ]
		  ifFalse: [ aClass package name asString ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> protocolNameOf: aMethodOrNil [

	^ aMethodOrNil ifNil: [ '' ] ifNotNil: [ (MCPCompiledMethodInfo fromMethod: aMethodOrNil) protocol ]
]

{ #category : 'recording' }
MCPChangesLeftBehind >> recordDuring: aBlock [
	"What aBlock answers."

	| announcer |
	announcer := SystemAnnouncer uniqueInstance.
	announcer
		when: ClassAdded send: #classAdded: to: self;
		when: ClassCommented send: #classCommented: to: self;
		when: ClassModifiedClassDefinition send: #classModified: to: self;
		when: ClassRemoved send: #classRemoved: to: self;
		when: ClassRenamed send: #classRenamed: to: self;
		when: MethodAdded send: #methodAdded: to: self;
		when: MethodModified send: #methodModified: to: self;
		when: MethodRecategorized send: #methodRecategorized: to: self;
		when: MethodRemoved send: #methodRemoved: to: self.
	^ aBlock ensure: [ announcer unsubscribe: self ]
]

{ #category : 'private' }
MCPChangesLeftBehind >> sortedTextsFrom: someTextsOrNils [

	^ (someTextsOrNils reject: [ :each | each isNil ]) asArray sort
]

{ #category : 'private' }
MCPChangesLeftBehind >> textForChangeOf: aName from: before to: now [

	| verb |
	verb := before ifNil: [ 'added ' ] ifNotNil: [ now ifNil: [ 'removed ' ] ifNotNil: [ 'changed ' ] ].
	^ verb , aName
]

{ #category : 'reporting' }
MCPChangesLeftBehind >> warnings [
	"None, or one that names the first changes and counts the others."

	| changes |
	changes := self changes.
	changes ifEmpty: [ ^ #(  ) ].
	^ { ('While the tests ran, code of a repository''s packages changed in the image and did not change back: {1}. An export would write that, so undo first what is not meant.'
		   format: { (MCPCommandError joinedNames: changes upTo: 5) }) }
]
