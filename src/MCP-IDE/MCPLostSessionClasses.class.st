"
The classes that a lost session had while it ran.

Pharo 13 builds a class again to change its definition, with the classes below it and, for a trait, those that use it. It logs each class it built as added. The log reads as if all of them were new. A later Pharo logs only the change.

A session can only make a class whose name is free. So an addition is of a new class when the session had none of that name, and Pharo only built the class again when it had one: from the save, from a load, or its own. A name is free again once its class is removed or renamed.

I am given the code changes of the session in their order, those of its loads included:

	sessionClasses := MCPLostSessionClasses renamedClasses: renamedClasses.
	changes reject: [ :each | sessionClasses hadClassAddedBy: each ]

renamedClasses, an MCPLostRenamedClasses, knows which classes the image had at its save.
"
Class {
	#name : 'MCPLostSessionClasses',
	#superclass : 'Object',
	#traits : 'EpTCodeChangeVisitor',
	#classTraits : 'EpTCodeChangeVisitor classTrait',
	#instVars : [
		'presence',
		'renamedClasses'
	],
	#category : 'MCP-IDE-Queries',
	#package : 'MCP-IDE',
	#tag : 'Queries'
}

{ #category : 'instance creation' }
MCPLostSessionClasses class >> renamedClasses: aRenamedClasses [

	^ self new
		  renamedClasses: aRenamedClasses;
		  yourself
]

{ #category : 'testing' }
MCPLostSessionClasses >> hadClassAddedBy: aChange [
	"Whether aChange, the next one of the session, adds a class that the session had already, which Pharo then only built again."

	(aChange mcpAddsClass and: [ self hasClassNamed: aChange behaviorAffectedName asString ]) ifTrue: [ ^ true ].
	aChange accept: self.
	^ false
]

{ #category : 'testing' }
MCPLostSessionClasses >> hasClassNamed: aClassName [

	^ presence at: aClassName ifAbsent: [ renamedClasses hadAtSave: aClassName ]
]

{ #category : 'initialization' }
MCPLostSessionClasses >> initialize [

	super initialize.
	presence := Dictionary new
]

{ #category : 'initialization' }
MCPLostSessionClasses >> renamedClasses: aRenamedClasses [

	renamedClasses := aRenamedClasses
]

{ #category : 'visitor' }
MCPLostSessionClasses >> visitBehaviorNameChange: aChange [

	presence
		at: aChange oldName asString put: false;
		at: aChange newName asString put: true
]

{ #category : 'visitor' }
MCPLostSessionClasses >> visitClassAddition: aChange [

	presence at: aChange behaviorAffectedName asString put: true
]

{ #category : 'visitor' }
MCPLostSessionClasses >> visitClassRemoval: aChange [

	presence at: aChange behaviorAffectedName asString put: false
]

{ #category : 'visitor' }
MCPLostSessionClasses >> visitCodeChange: aChange [
	"Any other change neither makes a class nor frees a name."

	
]

{ #category : 'visitor' }
MCPLostSessionClasses >> visitTraitAddition: aChange [

	self visitClassAddition: aChange
]

{ #category : 'visitor' }
MCPLostSessionClasses >> visitTraitRemoval: aChange [

	self visitClassRemoval: aChange
]
