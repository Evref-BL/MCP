"
Abstract instance-scoped catalog of MCP entries: tools, resources or prompts.

A registry owns one reusable instance of each entry, keyed and kept in the order the entries were discovered or added. Subclasses say what they hold, through registeredClass, and what each entry is filed under, through keyFor:.

A registry built with #default discovers its classes and keeps doing so: it outlives the classes it found, so it rediscovers them whenever the set of classes it takes in changes (classesToRegister). Entries added by hand survive that rediscovery as long as their class is loaded. A registry built with #empty is curated rather than discovered, holds exactly what was added to it, and never rediscovers.
"
Class {
	#name : 'MCPRegistry',
	#superclass : 'Object',
	#instVars : [
		'entries',
		'discoversClasses',
		'discoveredClasses',
		'changeListener',
		'keysChosenByHand'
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

	| entry key |
	entry := self newEntryFrom: aClassOrEntry.
	key := self keyFor: entry.
	(self includesKey: key) ifTrue: [
		Error signal: (String streamContents: [ :stream | stream << self registeredClass name << ' already registered: ' << key ]) ].
	self entriesByKey at: key put: entry.
	self keysChosenByHand add: key.
	self noteChanged.
	^ entry
]

{ #category : 'entries' }
MCPRegistry >> addAll: classesOrEntries [

	^ classesOrEntries collect: [ :each | self add: each ] as: Array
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

{ #category : 'discovery' }
MCPRegistry >> classesToRegister [
	"The auto-registering classes this registry takes in when it discovers: all of them, unless a subclass leaves some out."

	^ self autoRegisteringClasses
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
MCPRegistry >> newEntryFrom: aClassOrEntry [

	^ aClassOrEntry isBehavior
		  ifTrue: [ aClassOrEntry newForRegistry: self ]
		  ifFalse: [ aClassOrEntry ]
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
	self noteChanged
]

{ #category : 'entries' }
MCPRegistry >> removeKey: aKey [

	self entriesByKey
		removeKey: aKey asString
		ifAbsent: [ ^ self ].
	self keysChosenByHand remove: aKey asString ifAbsent: [  ].
	self noteChanged
]

{ #category : 'entries' }
MCPRegistry >> reset [

	discoversClasses := true.
	keysChosenByHand := Set new.
	discoveredClasses := self classesToRegister.
	entries := OrderedDictionary new.
	(self entriesFrom: discoveredClasses) do: [ :each | entries at: (self keyFor: each) put: each ].
	self noteChanged
]
