"
Abstract instance-scoped catalog of MCP entries: tools, resources or prompts.

A registry owns one reusable instance of each entry, keyed and kept in the order the entries were discovered or added. Subclasses say what they hold, through registeredClass, and what each entry is filed under, through keyFor: and, for a class discovery could take in, keyForClass:.

A registry built with #default discovers its classes and keeps doing so: it outlives the classes it found, so it rediscovers them whenever the set of classes it takes in changes (classesToRegister). Entries added by hand survive that rediscovery as long as their class is loaded. A registry built with #empty is curated rather than discovered, holds exactly what was added to it, and never rediscovers.

The user's choice (choice:, an MCPCatalogChoice) changes what a discovering registry holds: discovery leaves out the classes whose key it removes, and the entries it adds come after. It changes the defaults only, so an entry the code chose stays, and a curated registry takes nothing from it.
"
Class {
	#name : 'MCPRegistry',
	#superclass : 'Object',
	#instVars : [
		'entries',
		'discoversClasses',
		'discoveredClasses',
		'changeListener',
		'keysChosenByHand',
		'choice',
		'keysTheUserAdded'
	],
	#category : 'MCP-Registries',
	#package : 'MCP',
	#tag : 'Registries'
}

{ #category : 'instance creation' }
MCPRegistry class >> default [

	^ self new
		  reset;
		  yourself
]

{ #category : 'instance creation' }
MCPRegistry class >> empty [

	^ self new
]

{ #category : 'testing' }
MCPRegistry class >> isAbstract [

	^ self = MCPRegistry
]

{ #category : 'entries' }
MCPRegistry >> add: aClassOrEntry [
	"Add an entry the code chose. It replaces an entry the user's choice added under the same key: the choice changes the defaults only."

	| entry key |
	entry := self newEntryFrom: aClassOrEntry.
	key := self keyFor: entry.
	((self includesKey: key) and: [ (self keysTheUserAdded includes: key) not ]) ifTrue: [
		Error signal: (String streamContents: [ :stream | stream << self registeredClass name << ' already registered: ' << key ]) ].
	self keysTheUserAdded remove: key ifAbsent: [ ].
	self entriesByKey at: key put: entry.
	self keysChosenByHand add: key.
	self noteChanged.
	^ entry
]

{ #category : 'entries' }
MCPRegistry >> addAll: classesOrEntries [

	^ classesOrEntries collect: [ :each | self add: each ] as: Array
]

{ #category : 'private' }
MCPRegistry >> addUsersEntries [
	"Add the entries the user's choice gives, but under a key the catalog holds already: discovery left out every class whose key the choice adds, so the entry there is one the code chose, or one the choice gave first."

	self choice added do: [ :each |
			| key |
			key := self keyFor: each.
			(entries includesKey: key) ifFalse: [
					entries at: key put: each.
					self keysTheUserAdded add: key ] ]
]

{ #category : 'entries' }
MCPRegistry >> at: aKey ifAbsent: absentBlock [

	^ self entriesByKey at: aKey asString ifAbsent: absentBlock
]

{ #category : 'discovery' }
MCPRegistry >> autoRegisteringClasses [

	^ (self registeredClass allSubclasses select: [ :each | each isAbstract not and: [ each shouldAutoRegister ] ]) asSet
]

{ #category : 'change notification' }
MCPRegistry >> changeListener: aBlock [
	"Called with no arguments whenever what this registry holds changes. The server uses it to tell listening clients their cached list is stale."

	changeListener := aBlock
]

{ #category : 'user choice' }
MCPRegistry >> choice [
	"The user's choice: the entries discovery leaves out, and those it adds. None until a server gives one, and none for a registry built by an earlier MCP and kept running while MCP was loaded again."

	^ choice ifNil: [ self noChoice ]
]

{ #category : 'user choice' }
MCPRegistry >> choice: aChoice [
	"Take the user's choice, which changes what discovery registers: drop the entries the previous choice added, rediscover, then add the entries this one gives. A catalog the code built rather than discovered is exactly what its code says, so it takes neither."

	self keysTheUserAdded do: [ :each | entries removeKey: each ifAbsent: [ ] ].
	keysTheUserAdded := Set new.
	choice := aChoice.
	discoversClasses ifTrue: [
			self rediscoverClassesIfChanged.
			self addUsersEntries ].
	self noteChanged
]

{ #category : 'discovery' }
MCPRegistry >> classesToRegister [
	"The auto-registering classes this registry takes in when it discovers: all of them but those whose key the user's choice removes, or gives to an entry it adds, unless the code chose that key. A class the code chose stays discovered, so that its entry goes when the class does."

	| userChoice chosen addedKeys |
	userChoice := self choice.
	chosen := self keysChosenByHand.
	addedKeys := userChoice added collect: [ :each | self keyFor: each ] as: Set.
	^ self autoRegisteringClasses reject: [ :each |
			  | key |
			  key := self keyForClass: each.
			  (chosen includes: key) not and: [ (userChoice removes: key) or: [ addedKeys includes: key ] ] ]
]

{ #category : 'entries' }
MCPRegistry >> entries [

	^ self entriesByKey values asArray
]

{ #category : 'private' }
MCPRegistry >> entriesByKey [

	self rediscoverClassesIfChanged.
	^ entries
]

{ #category : 'discovery' }
MCPRegistry >> entriesFrom: someClasses [
	"New entries for someClasses, in the order they should be listed."

	^ (someClasses collect: [ :each | self newEntryFrom: each ]) asSortedCollection: [ :left :right |
		  self isEntry: left before: right ]
]

{ #category : 'testing' }
MCPRegistry >> includesKey: aKey [

	^ self entriesByKey includesKey: aKey asString
]

{ #category : 'initialization' }
MCPRegistry >> initialize [

	super initialize.
	self removeAll
]

{ #category : 'discovery' }
MCPRegistry >> isEntry: anEntry before: anotherEntry [

	^ (self keyFor: anEntry) <= (self keyFor: anotherEntry)
]

{ #category : 'discovery' }
MCPRegistry >> isKeptByHand: aKey [
	"Whether an entry stays though discovery no longer takes its class in: one the code chose stays while its class is loaded."

	^ (self keysChosenByHand includes: aKey) and: [ (entries at: aKey) class isObsolete not ]
]

{ #category : 'entries' }
MCPRegistry >> keyFor: anEntry [
	"Answer what anEntry is filed under: a tool's name, a resource's URI, a prompt's name."

	^ self subclassResponsibility
]

{ #category : 'discovery' }
MCPRegistry >> keyForClass: aClass [
	"Answer what an entry of aClass is filed under, without making one: discovery asks it of every class it could take in."

	^ self subclassResponsibility
]

{ #category : 'entries' }
MCPRegistry >> keys [

	^ self entriesByKey keys asArray
]

{ #category : 'private' }
MCPRegistry >> keysChosenByHand [
	"The keys of the entries the code chose rather than discovery: those it added, and those a subclass says it named. Lazily, for a registry built by an earlier MCP and kept running while MCP was loaded again."

	^ keysChosenByHand ifNil: [ keysChosenByHand := Set new ]
]

{ #category : 'private' }
MCPRegistry >> keysTheUserAdded [
	"The keys of the entries the user's choice added. Lazily, for a registry built by an earlier MCP and kept running while MCP was loaded again."

	^ keysTheUserAdded ifNil: [ keysTheUserAdded := Set new ]
]

{ #category : 'private' }
MCPRegistry >> newEntryFrom: aClassOrEntry [

	^ aClassOrEntry isBehavior
		  ifTrue: [ aClassOrEntry newForRegistry: self ]
		  ifFalse: [ aClassOrEntry ]
]

{ #category : 'user choice' }
MCPRegistry >> noChoice [
	"The choice of a user who made none."

	^ MCPCatalogChoice none
]

{ #category : 'change notification' }
MCPRegistry >> noteChanged [
	"A listener that raises must not take the change with it, so it is the listener's business to be safe."

	changeListener ifNil: [ ^ self ].
	changeListener value
]

{ #category : 'discovery' }
MCPRegistry >> rediscoverClassesIfChanged [
	"A discovering registry outlives the classes it found. Loading or removing them in a running image left it answering its old catalog until someone reset it by hand, so it notices here instead.

	It takes in what appeared and drops what vanished, rather than rebuilding. Rebuilding would undo every hand edit the catalog has had: an entry added by hand, and an entry deliberately removed, which would come back the next time any class was loaded.

	What was discovered is recorded last. Recording it first left a pass that failed partway claiming classes it had never filed, after which every later pass answered that nothing had changed."

	| discovered appeared vanished |
	discoversClasses ifFalse: [ ^ self ].
	discovered := self classesToRegister.
	discovered = discoveredClasses ifTrue: [ ^ self ].
	vanished := discoveredClasses difference: discovered.
	appeared := discovered difference: discoveredClasses.
	entries keys
		select: [ :each | (vanished includes: (entries at: each) class) and: [ (self isKeptByHand: each) not ] ]
		thenDo: [ :each |
			entries removeKey: each.
			self keysChosenByHand remove: each ifAbsent: [  ] ].
	(self entriesFrom: appeared) do: [ :entry |
			| key |
			key := self keyFor: entry.
			(entries includesKey: key) ifFalse: [ entries at: key put: entry ] ].
	discoveredClasses := discovered.
	self noteChanged
]

{ #category : 'entries' }
MCPRegistry >> registeredClass [
	"Answer the abstract class whose concrete subclasses this registry discovers."

	^ self subclassResponsibility
]

{ #category : 'entries' }
MCPRegistry >> removeAll [

	discoversClasses := false.
	discoveredClasses := nil.
	entries := OrderedDictionary new.
	keysChosenByHand := Set new.
	keysTheUserAdded := Set new.
	self noteChanged
]

{ #category : 'entries' }
MCPRegistry >> removeKey: aKey [

	self entriesByKey removeKey: aKey asString ifAbsent: [ ^ self ].
	self keysChosenByHand remove: aKey asString ifAbsent: [ ].
	self keysTheUserAdded remove: aKey asString ifAbsent: [ ].
	self noteChanged
]

{ #category : 'entries' }
MCPRegistry >> reset [

	discoversClasses := true.
	keysChosenByHand := Set new.
	keysTheUserAdded := Set new.
	discoveredClasses := self classesToRegister.
	entries := OrderedDictionary new.
	(self entriesFrom: discoveredClasses) do: [ :each | entries at: (self keyFor: each) put: each ].
	self addUsersEntries.
	self noteChanged
]
