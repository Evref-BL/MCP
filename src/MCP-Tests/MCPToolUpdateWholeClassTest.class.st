"
Tests that a class_update call asking for several changes makes them all or none, and says which in its answer.

Each test reads the class with plain Pharo code before and after the call: its definition, comment, methods and subclasses, its place under its superclass, and what the slots of its instances hold.
"
Class {
	#name : 'MCPToolUpdateWholeClassTest',
	#superclass : 'MCPToolAPITestCase',
	#category : 'MCP-Tests-Tools',
	#package : 'MCP-Tests',
	#tag : 'Tools'
}

{ #category : 'private - asserting' }
MCPToolUpdateWholeClassTest >> assert: aResult says: someLines [

	self assertDone: aResult.
	self assert: (self textFrom: aResult) lines asArray equals: someLines
]

{ #category : 'private - asserting' }
MCPToolUpdateWholeClassTest >> assertDone: aResult [

	self deny: (self resultIndicatesError: aResult) description: [ self textFrom: aResult ]
]

{ #category : 'private - asserting' }
MCPToolUpdateWholeClassTest >> assertRefused: aResult leaving: aState with: someInstances saying: aText [

	self assert: (self resultIndicatesError: aResult) description: 'The call was not refused'.
	self assert: (self stateWith: someInstances) equals: aState.
	self assert: (self textFrom: aResult) equals: aText
]

{ #category : 'private - asserting' }
MCPToolUpdateWholeClassTest >> assertSlotIsRenamedWith: someUpdates on: aBehavior [
	"A forced call that takes the variable Gone from the methods of aBehavior renames a slot too: in its accessors, and in the methods that read Gone, which are left reading an undeclared variable."

	self defineAccessorsOf: 'mcpWholeUpdateKept' in: aBehavior.
	self ensureMethodSource: 'direct ^ mcpWholeUpdateKept -> Gone' protocol: 'accessing' on: aBehavior.
	self ensureMethodSource: 'sent ^ self mcpWholeUpdateKept -> Gone' protocol: 'accessing' on: aBehavior.
	self deny: (self resultIndicatesError: (self update: someUpdates , {
					  (#comment -> 'Renamed.').
					  (#force -> true).
					  ((aBehavior isMeta
						    ifTrue: [ #classSlots ]
						    ifFalse: [ #slots ]) -> { (#rename -> { ('mcpWholeUpdateKept' -> 'renamed') } asDictionary) } asDictionary) })).
	self assert: (aBehavior localSlots collect: [ :each | each name ] as: Array) equals: #( #renamed ).
	self assertCollection: aBehavior localSelectors hasSameElements: #( #renamed #renamed: #direct #sent ).
	self assert: ((aBehavior >> #direct) sourceCode includesSubstring: 'renamed -> Gone').
	self assert: ((aBehavior >> #sent) sourceCode includesSubstring: 'self renamed -> Gone').
	self assert: aBehavior instanceSide comment equals: 'Renamed.'
]

{ #category : 'private - asserting' }
MCPToolUpdateWholeClassTest >> assertTheSlotTakesAFreedNameWith: someAssociations [
	"The call makes the changes, which take away the slot and the method named mcpWholeUpdateFreed that the target had from elsewhere, and gives that name to its slot and accessors."

	| instance target |
	target := self classNamed: 'MCPWholeUpdateTarget'.
	instance := self instanceOf: target holding: { ('mcpWholeUpdateOwn' -> 1) }.
	self assertDone: (self update:
			 someAssociations
			 , { (#slots -> { (#rename -> { ('mcpWholeUpdateOwn' -> 'mcpWholeUpdateFreed') } asDictionary) } asDictionary) }).
	self assert: (target allSlots collect: [ :each | each name ] as: Array) equals: #( mcpWholeUpdateFreed ).
	self assert: (instance perform: #mcpWholeUpdateFreed) equals: 1
]

{ #category : 'private - asserting' }
MCPToolUpdateWholeClassTest >> assertTheTargetIsRenamedWith: anAssociation [
	"The call makes the change and gives the target the new name, which the methods of createFamilyNamingTheTarget then answer it under."

	| renamed |
	self assertDone: (self update: {
				 anAssociation.
				 (#newName -> 'MCPWholeUpdateRenamed') }).
	renamed := self classNamed: 'MCPWholeUpdateRenamed'.
	{
		renamed.
		(self classNamed: 'MCPWholeUpdateChild') } do: [ :each | self assert: (each new perform: #target) identicalTo: renamed ]
]

{ #category : 'private - fixtures' }
MCPToolUpdateWholeClassTest >> create: aClassName under: aSuperclassName slots: someSlots [

	^ self
		  createClassNamed: aClassName
		  superclassName: aSuperclassName
		  slots: someSlots
		  classSlots: #(  )
]

{ #category : 'private - fixtures' }
MCPToolUpdateWholeClassTest >> createFamilyNamingTheTarget [
	"The target, under an old superclass and above a subclass, both it and the subclass with a method that names it."

	self create: 'MCPWholeUpdateOldParent' under: 'Object' slots: #(  ).
	{
		(self create: 'MCPWholeUpdateTarget' under: 'MCPWholeUpdateOldParent' slots: #(  )).
		(self create: 'MCPWholeUpdateChild' under: 'MCPWholeUpdateTarget' slots: #(  )) } do: [ :each |
		self ensureMethodSource: 'target ^ MCPWholeUpdateTarget' protocol: 'accessing' on: each ]
]

{ #category : 'private - fixtures' }
MCPToolUpdateWholeClassTest >> createParentUsingATraitWithSlots: someSlots [
	"Under a class that uses a trait, Pharo drops without a word a slot that the class and its new superclass both define."

	self createTraitNamed: 'TMCPWholeUpdateTrait' slots: #(  ).
	^ self buildClassWith: ((self classCreationNamed: 'MCPWholeUpdateParent' superclassName: 'Object')
			   slots: someSlots;
			   traits: #( 'TMCPWholeUpdateTrait' );
			   yourself)
]

{ #category : 'private - fixtures' }
MCPToolUpdateWholeClassTest >> createTargetWithSlots: someSlots [

	^ self create: 'MCPWholeUpdateTarget' under: 'Object' slots: someSlots
]

{ #category : 'private - fixtures' }
MCPToolUpdateWholeClassTest >> defineAccessorsOf: aSlotName in: aClass [

	self ensureMethodSource: ('{1} ^ {1}' format: { aSlotName }) protocol: 'accessing' on: aClass.
	self ensureMethodSource: ('{1}: anObject {1} := anObject' format: { aSlotName }) protocol: 'accessing' on: aClass
]

{ #category : 'private - reading' }
MCPToolUpdateWholeClassTest >> definitionOf: aClass [
	"All that defines the class, but its place among other classes and its instances."

	^ {
		  aClass superclass name.
		  (aClass slots collect: [ :each | each definitionString ] as: Array).
		  (aClass classSide slots collect: [ :each | each definitionString ] as: Array).
		  aClass classVarNames asArray.
		  aClass sharedPools asArray.
		  aClass traitComposition asString.
		  aClass classLayout class name.
		  aClass packageName asString.
		  aClass packageTagName asString.
		  aClass comment.
		  ((aClass localMethods collect: [ :each | each selector -> each sourceCode ] as: Array) sorted: [ :a :b | a key <= b key ]) }
]

{ #category : 'private - classes' }
MCPToolUpdateWholeClassTest >> fixtureClassNames [

	^ #( 'TMCPWholeUpdateTrait' 'MCPWholeUpdateOldParent' 'MCPWholeUpdateParent' 'MCPWholeUpdateTaken' 'MCPWholeUpdateTarget'
	     'MCPWholeUpdateRenamed' 'MCPWholeUpdateChild' 'MCPWholeUpdateOtherChild' 'MCPWholeUpdateGrandchild' )
]

{ #category : 'private - fixtures' }
MCPToolUpdateWholeClassTest >> instanceOf: aClass holding: someAssociations [

	| instance |
	instance := aClass new.
	someAssociations do: [ :each | instance instVarNamed: each key put: each value ].
	^ instance
]

{ #category : 'private - reading' }
MCPToolUpdateWholeClassTest >> stateWith: someInstances [
	"The target, its subclasses and what the slots of someInstances hold, and whether its superclass lists it once."

	| target |
	target := self classNamed: 'MCPWholeUpdateTarget'.
	^ {
		  ((target withAllSubclasses asSortedCollection: [ :a :b | a name <= b name ])
			   collect: [ :each | self definitionOf: each ]
			   as: Array).
		  (target superclass subclasses occurrencesOf: target).
		  (someInstances collect: [ :each | self valuesIn: each ] as: Array) }
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAClassIsNotGivenTheNameOfAVariableItGets [
	"Its methods that name it would read the variable instead. A rename does not read force, so the answer does not advise it."

	| results state target |
	(self create: 'MCPWholeUpdateParent' under: 'Object' slots: #(  )) addClassVarNamed: 'MCPWholeUpdateRenamed'.
	(self create: 'MCPWholeUpdateOldParent' under: 'SharedPool' slots: #(  )) addClassVarNamed: 'MCPWholeUpdateRenamed'.
	target := self createTargetWithSlots: #(  ).
	self ensureMethodSource: 'itself ^ MCPWholeUpdateTarget' protocol: 'accessing' on: target.
	state := self stateWith: #(  ).
	results := {
		           (#sharedVariables -> #( 'MCPWholeUpdateRenamed' )).
		           (#superclass -> 'MCPWholeUpdateParent').
		           (#sharedPools -> #( 'MCPWholeUpdateOldParent' )) } collect: [ :each |
			           self update: {
					           each.
					           (#newName -> 'MCPWholeUpdateRenamed') } ].
	self assert: (self stateWith: #(  )) equals: state.
	results do: [ :each |
			| text |
			text := self textFrom: each.
			self assert: (text beginsWith: 'Unable to rename class MCPWholeUpdateTarget to MCPWholeUpdateRenamed: ').
			self assert: (text endsWith: 'Nothing was changed.').
			self deny: (text includesSubstring: 'force') ]
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAClassIsNotGivenTheNameOfAnArgument [
	"Pharo finds the argument while it plans the rename, once its other checks are done."

	| result state |
	self
		ensureMethodSource: 'itself ^ [ :MCPWholeUpdateRenamed | MCPWholeUpdateTarget ]'
		protocol: 'accessing'
		on: (self createTargetWithSlots: #(  )).
	state := self stateWith: #(  ).
	result := self update: {
			          (#comment -> 'Renamed.').
			          (#newName -> 'MCPWholeUpdateRenamed') }.
	self assert: (self resultIndicatesError: result).
	self assert: (self stateWith: #(  )) equals: state.
	self assert: ((self textFrom: result) endsWith: '. Nothing was changed.')
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAClassIsNotRenamedUnderItselfOrItsSubclass [
	"Checked under such a superclass, the rename would follow its superclasses without an end."

	| state |
	self createFamilyNamingTheTarget.
	state := self stateWith: #(  ).
	#( 'MCPWholeUpdateTarget' 'MCPWholeUpdateChild' ) do: [ :each |
			self
				assertRefused: (self update: {
							 (#superclass -> each).
							 (#newName -> 'MCPWholeUpdateRenamed') })
				leaving: state
				with: #(  )
				saying:
					('Unable to reparent class MCPWholeUpdateTarget to superclass {1}: Trying to build a circular hierarchy. Nothing was changed.'
						 format: { each }) ]
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testAClassTakesTheNameOfAClassVariableThatGoes [

	self createFamilyNamingTheTarget.
	(self classNamed: 'MCPWholeUpdateTarget') addClassVarNamed: 'MCPWholeUpdateRenamed'.
	self assertTheTargetIsRenamedWith: #sharedVariables -> #(  )
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testAClassTakesTheNameOfAVariableOfTheOldSuperclass [

	self createFamilyNamingTheTarget.
	(self classNamed: 'MCPWholeUpdateOldParent') addClassVarNamed: 'MCPWholeUpdateRenamed'.
	self assertTheTargetIsRenamedWith: #superclass -> 'Object'
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testAClassThatNamesItselfIsRenamed [
	"Pharo 14 looks for the method under the name the class no longer has."

	| target |
	target := self createTargetWithSlots: #(  ).
	self ensureMethodSource: 'itself ^ MCPWholeUpdateTarget' protocol: 'accessing' on: target.
	self
		assert: (self update: {
					 (#newName -> 'MCPWholeUpdateRenamed').
					 (#comment -> 'Renamed.') })
		says: #( 'Applied 2 updates to class MCPWholeUpdateTarget:' 'Set comment for class MCPWholeUpdateTarget.'
			   'Renamed class MCPWholeUpdateTarget to MCPWholeUpdateRenamed.' ).
	self assert: target name equals: #MCPWholeUpdateRenamed.
	self assert: (target new perform: #itself) identicalTo: target
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAClassWithALayoutWithoutSlotsGetsNone [
	"Pharo reports no failure and gives the class no slot, whether the slot is the only change or not."

	| state |
	self createTraitNamed: 'TMCPWholeUpdateTrait' slots: #( inTrait ).
	self createTargetWithSlots: #(  ).
	self assertDone: (self update: { (#layout -> 'ByteLayout') }).
	state := self stateWith: #(  ).
	{
		(#slots -> { (#add -> #( 'new' )) } asDictionary).
		(#traits -> #( 'TMCPWholeUpdateTrait' )) }
		with: { 'Failed to add slot new to class MCPWholeUpdateTarget'. 'Unable to replace traits for class MCPWholeUpdateTarget' }
		do: [ :change :failure |
				#( #(  ) #( 'A comment.' ) ) do: [ :comments |
						| result |
						result := self update: { change } , (comments collect: [ :each | #comment -> each ]).
						self assert: (self resultIndicatesError: result).
						self assert: (self stateWith: #(  )) equals: state.
						self assert: ((self textFrom: result) beginsWith: failure , ': With ByteLayout, the class can have no slots') ] ]
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testALayoutThatPharoCannotGiveLeavesTheClassUnderItsSuperclass [
	"Pharo 13 and 14 cannot give a layout without slots to the instances of a class. When it has a subclass, they find out once the class is out of its superclass's subclasses. The other versions do it."

	| instances result state target |
	self create: 'MCPWholeUpdateOldParent' under: 'Object' slots: #(  ).
	target := self create: 'MCPWholeUpdateTarget' under: 'MCPWholeUpdateOldParent' slots: #( 'own' ).
	self create: 'MCPWholeUpdateChild' under: 'MCPWholeUpdateTarget' slots: #(  ).
	instances := { (self instanceOf: target holding: { ('own' -> 1) }) }.
	state := self stateWith: instances.
	result := self update: {
			          (#superclass -> 'Object').
			          (#layout -> 'ByteLayout').
			          (#slots -> { (#remove -> #( 'own' )) } asDictionary) }.
	(self resultIndicatesError: result) ifFalse: [
			self assert: target superclass identicalTo: Object.
			^ self assert: target classLayout class identicalTo: ByteLayout ].
	self assert: (self stateWith: instances) equals: state.
	self assert: ((self textFrom: result) endsWith: '. Nothing was changed.')
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testALayoutWithoutSlotsComesWithTheRemovalOfTheSlots [

	| target |
	target := self createTargetWithSlots: #( own ).
	self assertDone: (self update: {
				 (#layout -> 'ByteLayout').
				 (#slots -> { (#remove -> #( 'own' )) } asDictionary) }).
	self assert: target classLayout class identicalTo: ByteLayout.
	self assertEmpty: target slots
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testALayoutWithoutSlotsDropsNoSlotUnasked [
	"Pharo drops them without a word, alone or with other changes, and the methods using them read undeclared variables."

	| instances state target |
	target := self createTargetWithSlots: #( own used ).
	self defineAccessorsOf: 'used' in: target.
	instances := { (self instanceOf: target holding: { ('own' -> 1) }) }.
	state := self stateWith: instances.
	{
		#(  ).
		{ (#comment -> 'Bytes.') }.
		{ (#sharedVariables -> #( 'Shared' )) } } do: [ :others |
			| result |
			result := self update: { (#layout -> 'ByteLayout') } , others.
			self assert: (self resultIndicatesError: result).
			self assert: (self stateWith: instances) equals: state.
			self assert: ((self textFrom: result) includesSubstring:
					 'With ByteLayout, the class can have no slots, and it has own, used. Remove them in the same call') ].
	self
		assertRefused: (self update: {
					 (#layout -> 'ByteLayout').
					 (#slots -> { (#remove -> #( 'own' 'used' )) } asDictionary) })
		leaving: state
		with: instances
		saying:
		'Refactoring warning for changeDefinition: Methods use what this change takes away, and would read undeclared variables: MCPWholeUpdateTarget>>used (used); MCPWholeUpdateTarget>>used: (used). Rerun with force: true to proceed anyway. Nothing was changed.'
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testALayoutWithoutSlotsTakesNoSlotPatch [
	"Pharo drops the slots of such a class: a slot to rename or push down is gone, and one to add or pull up never comes."

	| child instances state target |
	target := self createTargetWithSlots: #( own ).
	child := self create: 'MCPWholeUpdateChild' under: 'MCPWholeUpdateTarget' slots: #( inChild ).
	instances := {
		             (self instanceOf: target holding: { ('own' -> 1) }).
		             (self instanceOf: child holding: {
				              ('own' -> 2).
				              ('inChild' -> 3) }) }.
	state := self stateWith: instances.
	{
		(#rename -> { ('own' -> 'other') } asDictionary).
		(#pushDown -> #( 'own' )).
		(#pullUp -> #( 'inChild' )).
		(#add -> #( 'new' )) }
		with:
			{ 'Unable to change the definition of class MCPWholeUpdateTarget'.
			'Failed to push down slot own from class MCPWholeUpdateTarget'. 'Failed to pull up slot inChild to class MCPWholeUpdateTarget'.
			'Unable to change the definition of class MCPWholeUpdateTarget' }
		do: [ :patch :failure |
				self
					assertRefused: (self update: {
								 (#layout -> 'ByteLayout').
								 (#slots -> { patch } asDictionary) })
					leaving: state
					with: instances
					saying: failure , ': With ByteLayout, the class can have no slots. Nothing was changed.' ]
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testANameThatIsNoSlotNameIsNotGivenToASlot [
	"Pharo takes an empty name and one with a space for no slot and for two, and the value is lost."

	| child instances state target |
	target := self createTargetWithSlots: #( own ).
	child := self create: 'MCPWholeUpdateChild' under: 'MCPWholeUpdateTarget' slots: #(  ).
	instances := {
		             (self instanceOf: target holding: { ('own' -> 1) }).
		             (self instanceOf: child holding: { ('own' -> 3) }) }.
	state := self stateWith: instances.
	#( 'bad-name' '' 'bad name' ) do: [ :name |
			self
				assertRefused: (self update: { (#slots -> {
							  (#add -> #( 'extra' )).
							  (#rename -> { ('own' -> name) } asDictionary) } asDictionary) })
				leaving: state
				with: instances
				saying:
					('Failed to rename slot own to {1} in class MCPWholeUpdateTarget: "{1}" is not a valid instance variable name. Nothing was changed.'
						 format: { name }).
			self
				assertRefused: (self update: { (#slots -> { (#rename -> { ('own' -> name) } asDictionary) } asDictionary) })
				leaving: state
				with: instances
				saying:
				('Failed to rename slot own to {1} in class MCPWholeUpdateTarget: "{1}" is not a valid instance variable name' format:
					 { name }) ]
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testANameThatIsTakenMovesNothing [

	| result state |
	self createTargetWithSlots: #(  ).
	self create: 'MCPWholeUpdateTaken' under: 'Object' slots: #(  ).
	state := self stateWith: #(  ).
	result := self update: {
			          (#newName -> 'MCPWholeUpdateTaken').
			          (#tag -> 'Elsewhere') }.
	self assert: (self resultIndicatesError: result).
	self assert: (self stateWith: #(  )) equals: state.
	self assert: ((self textFrom: result) endsWith: '. Nothing was changed.')
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testANameTheNewSuperclassHasIsNotGivenToASlot [
	"The rename is made after the class has moved, when the name is taken: read against the class as it is now, it could be made."

	| state |
	self createParentUsingATraitWithSlots: #( taken ).
	self createTargetWithSlots: #( own ).
	state := self stateWith: #(  ).
	self
		assertRefused: (self update: {
					 (#superclass -> 'MCPWholeUpdateParent').
					 (#slots -> { (#rename -> { ('own' -> 'taken') } asDictionary) } asDictionary) })
		leaving: state
		with: #(  )
		saying:
		'Failed to rename slot own to taken in class MCPWholeUpdateTarget: taken is already defined in the class MCPWholeUpdateTarget or its hierarchy. Nothing was changed.'
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAPackageNameThatIsRefusedSetsNoComment [
	"From Pharo 14, the name of a new package begins with an uppercase letter. Before it, any does."

	| result state |
	self createTargetWithSlots: #(  ).
	state := self stateWith: #(  ).
	result := self update: {
			          (#package -> 'mcpWholeUpdateLowercase').
			          (#comment -> 'Moved.') }.
	(self resultIndicatesError: result) ifFalse: [
			^ [
				  self assert: (self classNamed: 'MCPWholeUpdateTarget') packageName asString equals: 'mcpWholeUpdateLowercase'.
				  self assert: (self classNamed: 'MCPWholeUpdateTarget') comment equals: 'Moved.' ] ensure: [
				  self withoutEpiceaDuring: [
					  self packageOrganizer removePackage: (self packageOrganizer packageNamed: 'mcpWholeUpdateLowercase') ] ] ].
	self
		assertRefused: result
		leaving: state
		with: #(  )
		saying:
		'Unable to move class MCPWholeUpdateTarget to package mcpWholeUpdateLowercase: Package names should be uppercase. Nothing was changed.'
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAPatchThatNamesASlotTwiceIsRefused [

	| state |
	self createTargetWithSlots: #( own ).
	state := self stateWith: #(  ).
	self
		assertRefused: (self update: { (#slots -> {
					  (#rename -> { ('own' -> 'other') } asDictionary).
					  (#remove -> #( 'own' )).
					  (#add -> #( 'new' )) } asDictionary) })
		leaving: state
		with: #(  )
		saying: 'The slots patch names own twice. Name a slot once, or in both remove and add to replace its definition.'
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testARemovalOfAUsedSlotAddsNoSlot [
	"The same call given again with force makes the whole change: nothing it asks for is there already."

	| instances state target updates |
	target := self createTargetWithSlots: #( limits ).
	self defineAccessorsOf: 'limits' in: target.
	instances := { (self instanceOf: target holding: { ('limits' -> 1) }) }.
	state := self stateWith: instances.
	updates := {
		           (#comment -> 'A controller.').
		           (#slots -> {
			            (#remove -> #( 'limits' )).
			            (#add -> #( 'options' 'steps' )) } asDictionary) }.
	self
		assertRefused: (self update: updates)
		leaving: state
		with: instances
		saying:
		'Refactoring warning for changeDefinition: Methods use what this change takes away, and would read undeclared variables: MCPWholeUpdateTarget>>limits (limits); MCPWholeUpdateTarget>>limits: (limits). Rerun with force: true to proceed anyway. Nothing was changed.'.
	self deny: (self resultIndicatesError: (self update: updates , { (#force -> true) })).
	self assert: target slotNames equals: #( #options #steps ).
	self assert: target comment equals: 'A controller.'
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testARemovalOfAUsedSlotRemovesNoOther [

	| state target |
	target := self createTargetWithSlots: #( unused used ).
	self defineAccessorsOf: 'used' in: target.
	state := self stateWith: #(  ).
	self
		assertRefused: (self update: { (#slots -> { (#remove -> #( 'unused' 'used' )) } asDictionary) })
		leaving: state
		with: #(  )
		saying:
		'Refactoring warning for changeDefinition: Methods use what this change takes away, and would read undeclared variables: MCPWholeUpdateTarget>>used (used); MCPWholeUpdateTarget>>used: (used). Rerun with force: true to proceed anyway. Nothing was changed.'
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotInRemoveAndAddIsReplaced [
	"Its definition is replaced, and the instances keep its value."

	| instance target |
	target := self createTargetWithSlots: #( starting limit ).
	self defineAccessorsOf: 'limit' in: target.
	instance := self instanceOf: target holding: { ('limit' -> 5) }.
	self
		assert: (self update: { (#slots -> {
					  (#remove -> #( 'starting' 'limit' )).
					  (#add -> #( 'count' 'limit => InitializedSlot default: 3' )) } asDictionary) })
		says: #( 'Applied 4 updates to class MCPWholeUpdateTarget:' 'Removed slot starting from class MCPWholeUpdateTarget.'
			   'Removed slot limit from class MCPWholeUpdateTarget.' 'Added slot count to class MCPWholeUpdateTarget.'
			   'Added slot limit => InitializedSlot default: 3 to class MCPWholeUpdateTarget.' ).
	self assert: (target slots collect: [ :each | each class name ] as: Array) equals: #( #InstanceVariableSlot #InitializedSlot ).
	self assert: (self valuesIn: instance) equals: {
			(#count -> nil).
			(#limit -> 5) }
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotIsRenamedInMethodsLeftWithoutAClassVariable [
	"From Pharo 14, a method that reads an undeclared variable does not compile unless the compiler is told to let it."

	| instance target |
	target := self createTargetWithSlots: #( 'mcpWholeUpdateKept' ).
	target addClassVarNamed: 'Gone'.
	instance := self instanceOf: target holding: { ('mcpWholeUpdateKept' -> 1) }.
	self assertSlotIsRenamedWith: { (#sharedVariables -> #(  )) } on: target.
	self assert: (self valuesIn: instance) equals: { (#renamed -> 1) }
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotIsRenamedInMethodsLeftWithoutAVariableOfTheOldSuperclass [

	(self create: 'MCPWholeUpdateOldParent' under: 'Object' slots: #(  )) addClassVarNamed: 'Gone'.
	self
		assertSlotIsRenamedWith: { (#superclass -> 'Object') }
		on: (self create: 'MCPWholeUpdateTarget' under: 'MCPWholeUpdateOldParent' slots: #( 'mcpWholeUpdateKept' ))
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotIsRenamedInMethodsLeftWithoutAnotherSlot [
	"On either side of the class, whose name then changes in such a method too."

	| instance renamed target updates |
	target := self
		          createClassNamed: 'MCPWholeUpdateTarget'
		          superclassName: 'Object'
		          slots: #( 'kept' 'gone' )
		          classSlots: #( 'classKept' 'classGone' ).
	self ensureMethodSource: 'sum ^ { kept. gone. MCPWholeUpdateTarget }' protocol: 'accessing' on: target.
	self ensureMethodSource: 'sum ^ { classKept. classGone }' protocol: 'accessing' on: target class.
	target instVarNamed: 'classKept' put: 2.
	instance := self instanceOf: target holding: { ('kept' -> 1) }.
	updates := {
		           (#slots -> {
			            (#remove -> #( 'gone' )).
			            (#rename -> { ('kept' -> 'renamed') } asDictionary) } asDictionary).
		           (#classSlots -> {
			            (#remove -> #( 'classGone' )).
			            (#rename -> { ('classKept' -> 'classRenamed') } asDictionary) } asDictionary).
		           (#comment -> 'Renamed.').
		           (#newName -> 'MCPWholeUpdateRenamed').
		           (#force -> true) }.
	self deny: (self resultIndicatesError: (self update: updates)).
	renamed := self classNamed: 'MCPWholeUpdateRenamed'.
	self assert: renamed identicalTo: target.
	self assert: renamed comment equals: 'Renamed.'.
	self assert: (self valuesIn: instance) equals: { (#renamed -> 1) }.
	self assert: (renamed instVarNamed: 'classRenamed') equals: 2.
	self assert: (renamed >> #sum) sourceCode substrings equals: 'sum ^ { renamed. gone. MCPWholeUpdateRenamed }' substrings.
	self assert: (renamed class >> #sum) sourceCode substrings equals: 'sum ^ { classRenamed. classGone }' substrings
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testASlotMoveThatIsRefusedAddsNoSlot [

	| result state |
	self createTargetWithSlots: #( own ).
	state := self stateWith: #(  ).
	result := self update: { (#slots -> {
			           (#pullUp -> #( 'own' )).
			           (#add -> #( 'new' )) } asDictionary) }.
	self
		assertRefused: result
		leaving: state
		with: #(  )
		saying:
		'Failed to pull up slot own to class MCPWholeUpdateTarget: MCPWholeUpdateTarget already has own. pullUp moves a slot into the class it names, from the subclasses that define it: name Object to move own up from MCPWholeUpdateTarget. Nothing was changed.'.
	self assert: ((self errorFrom: result) at: #failedUpdate) equals: 'pullUpSlot'.
	self assert: ((self errorFrom: result) at: #appliedUpdates) equals: #(  ).
	self assert: ((self errorFrom: result) at: #skippedUpdates) equals: #( 'addSlot' )
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotOfTheOldSuperclassIsAdded [
	"The class's methods keep a slot of that name, so nothing warns that they would lose it, and the instances keep its value."

	| instance target |
	self create: 'MCPWholeUpdateOldParent' under: 'Object' slots: #( old ).
	target := self create: 'MCPWholeUpdateTarget' under: 'MCPWholeUpdateOldParent' slots: #(  ).
	self defineAccessorsOf: 'old' in: target.
	instance := self instanceOf: target holding: { ('old' -> 1) }.
	self
		assert: (self update: {
					 (#superclass -> 'Object').
					 (#slots -> { (#add -> #( 'old' )) } asDictionary) })
		says: #( 'Applied 2 updates to class MCPWholeUpdateTarget:' 'Reparented class MCPWholeUpdateTarget to superclass Object.'
			   'Added slot old to class MCPWholeUpdateTarget.' ).
	self assert: target slotNames equals: #( #old ).
	self assert: (instance perform: #old) equals: 1
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testASlotOnlyTheOldSuperclassDefinesIsNotRemoved [

	| instances state |
	self create: 'MCPWholeUpdateOldParent' under: 'Object' slots: #( old ).
	instances := { (self
		              instanceOf: (self create: 'MCPWholeUpdateTarget' under: 'MCPWholeUpdateOldParent' slots: #(  ))
		              holding: { ('old' -> 1) }) }.
	state := self stateWith: instances.
	self
		assertRefused: (self update: {
					 (#superclass -> 'Object').
					 (#slots -> {
						  (#remove -> #( 'old' )).
						  (#add -> #( 'new' )) } asDictionary) })
		leaving: state
		with: instances
		saying:
		'Unable to change the definition of class MCPWholeUpdateTarget: The variable old is not directly defined in the class MCPWholeUpdateTarget. Nothing was changed.'
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testASlotRenameThatIsRefusedAddsNoSlot [
	"The accessor cannot be renamed, since a class outside the hierarchy defines its selector too."

	| other state |
	self defineAccessorsOf: 'mcpWholeUpdateError' in: (self createTargetWithSlots: #( mcpWholeUpdateError )).
	other := self create: 'MCPWholeUpdateTaken' under: 'Object' slots: #( mcpWholeUpdateError ).
	self defineAccessorsOf: 'mcpWholeUpdateError' in: other.
	state := self stateWith: #(  ).
	self
		assertRefused: (self update: { (#slots -> {
					  (#rename -> { ('mcpWholeUpdateError' -> 'failure') } asDictionary).
					  (#add -> #( 'text' )) } asDictionary) })
		leaving: state
		with: #(  )
		saying:
		'Failed to rename slot mcpWholeUpdateError to failure in class MCPWholeUpdateTarget: Cannot rename accessor mcpWholeUpdateError: other classes define it too (MCPWholeUpdateTaken), and its senders cannot be told from theirs. Rename the accessors with method_update and a scope first, then the slot. Nothing was changed.'
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotTakesTheNameOfOneOfATraitThatGoes [
	"The rename changes the symbols that name the accessors in all the image, in this method too if it had one."

	| target |
	self defineAccessorsOf: 'mcpWholeUpdateFreed' in: (self createTraitNamed: 'TMCPWholeUpdateTrait' slots: #( mcpWholeUpdateFreed )).
	target := self createTargetWithSlots: { 'mcpWholeUpdateOwn' asSymbol }.
	self assertDone: (self update: { (#traits -> #( 'TMCPWholeUpdateTrait' )) }).
	self defineAccessorsOf: 'mcpWholeUpdateOwn' in: target.
	self assertTheSlotTakesAFreedNameWith: { (#traits -> #(  )) }
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotTakesTheNameOfOneOfTheOldSuperclass [
	"The rename changes the symbols that name the accessors in all the image, in this method too if it had one."

	self
		defineAccessorsOf: 'mcpWholeUpdateFreed'
		in: (self create: 'MCPWholeUpdateOldParent' under: 'Object' slots: #( mcpWholeUpdateFreed )).
	self
		defineAccessorsOf: 'mcpWholeUpdateOwn'
		in: (self create: 'MCPWholeUpdateTarget' under: 'MCPWholeUpdateOldParent' slots: { 'mcpWholeUpdateOwn' asSymbol }).
	self assertTheSlotTakesAFreedNameWith: { (#superclass -> 'Object') }
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotTheNewSuperclassHasIsRemoved [
	"Pharo refuses to move a class under a superclass that defines a slot the class still has. The slot goes in the same change, its methods read the superclass's and its value stays."

	| instance target |
	self create: 'MCPWholeUpdateParent' under: 'Object' slots: #( shared ).
	target := self createTargetWithSlots: #( shared ).
	self defineAccessorsOf: 'shared' in: target.
	instance := self instanceOf: target holding: { ('shared' -> 1) }.
	self
		assert: (self update: {
					 (#superclass -> 'MCPWholeUpdateParent').
					 (#slots -> { (#remove -> #( 'shared' )) } asDictionary) })
		says:
			#( 'Applied 2 updates to class MCPWholeUpdateTarget:' 'Reparented class MCPWholeUpdateTarget to superclass MCPWholeUpdateParent.'
			   'Removed slot shared from class MCPWholeUpdateTarget.' ).
	self assert: target superclass name equals: #MCPWholeUpdateParent.
	self assertEmpty: target slots.
	self assert: (instance perform: #shared) equals: 1
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testASlotTheNewSuperclassHasIsRemovedUnderATrait [
	"Under a superclass that uses a trait, Pharo removes the slot itself, and a removal made after that finds none."

	| instance target |
	self createParentUsingATraitWithSlots: #( enabled ).
	target := self createTargetWithSlots: #( enabled ).
	self defineAccessorsOf: 'enabled' in: target.
	instance := self instanceOf: target holding: { ('enabled' -> true) }.
	self
		assert: (self update: {
					 (#superclass -> 'MCPWholeUpdateParent').
					 (#slots -> {
						  (#remove -> #( 'enabled' )).
						  (#add -> #( 'action' )) } asDictionary).
					 (#comment -> 'A button.') })
		says:
			#( 'Applied 4 updates to class MCPWholeUpdateTarget:' 'Reparented class MCPWholeUpdateTarget to superclass MCPWholeUpdateParent.'
			   'Removed slot enabled from class MCPWholeUpdateTarget.' 'Added slot action to class MCPWholeUpdateTarget.'
			   'Set comment for class MCPWholeUpdateTarget.' ).
	self assert: target slotNames equals: #( #action ).
	self assert: target comment equals: 'A button.'.
	self assert: (self valuesIn: instance) equals: {
			(#enabled -> true).
			(#action -> nil) }
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testASubclassSlotTheNewSuperclassHasIsRefused [

	| instances state target |
	self create: 'MCPWholeUpdateParent' under: 'Object' slots: #( shared ).
	target := self createTargetWithSlots: #( gone ).
	instances := {
		             (self instanceOf: target holding: { ('gone' -> 1) }).
		             (self instanceOf: (self create: 'MCPWholeUpdateChild' under: 'MCPWholeUpdateTarget' slots: #( shared )) holding: {
				              ('gone' -> 1).
				              ('shared' -> 2) }) }.
	state := self stateWith: instances.
	self
		assertRefused: (self update: {
					 (#superclass -> 'MCPWholeUpdateParent').
					 (#slots -> { (#remove -> #( 'gone' )) } asDictionary) })
		leaving: state
		with: instances
		saying:
		'Unable to change the definition of class MCPWholeUpdateTarget: shared is already defined in the subclass MCPWholeUpdateChild. Nothing was changed.'
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testASubclassWithALayoutWithoutSlotsIsGivenNone [
	"Pharo finds out that the subclass cannot follow once it has replaced the class."

	| state |
	self create: 'MCPWholeUpdateParent' under: 'Object' slots: #( inParent ).
	self createTraitNamed: 'TMCPWholeUpdateTrait' slots: #( inTrait ).
	self createTargetWithSlots: #(  ).
	self create: 'MCPWholeUpdateChild' under: 'MCPWholeUpdateTarget' slots: #(  ).
	self create: 'MCPWholeUpdateOtherChild' under: 'MCPWholeUpdateTarget' slots: #( inChild ).
	self assertDone: (self callToolNamed: 'class_update' withArguments: {
				 (#name -> 'MCPWholeUpdateChild').
				 (#layout -> 'ByteLayout') } asDictionary).
	state := self stateWith: #(  ).
	{
		(#slots -> { (#add -> #( 'new' )) } asDictionary).
		(#slots -> { (#pullUp -> #( 'inChild' )) } asDictionary).
		(#superclass -> 'MCPWholeUpdateParent').
		(#traits -> #( 'TMCPWholeUpdateTrait' )) } do: [ :change |
			{
				#(  ).
				{ (#sharedVariables -> #( 'Shared' )) } } do: [ :others |
					| result |
					result := self update: { change } , others.
					self assert: (self resultIndicatesError: result).
					self assert: (self stateWith: #(  )) equals: state.
					self assert:
						((self textFrom: result) includesSubstring: 'With ByteLayout, the subclass MCPWholeUpdateChild can inherit no slots') ] ]
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAnAccessorIsNotRenamedToASelectorTheNewSuperclassOrTraitDefines [

	| state target trait |
	self
		ensureMethodSource: 'renamed ^ 1'
		protocol: 'accessing'
		on: (self create: 'MCPWholeUpdateParent' under: 'Object' slots: #(  )).
	trait := self createTraitNamed: 'TMCPWholeUpdateTrait' slots: #(  ).
	self ensureMethodSource: 'renamed ^ 1' protocol: 'accessing' on: trait.
	target := self createTargetWithSlots: #( mcpWholeUpdateCount ).
	self defineAccessorsOf: 'mcpWholeUpdateCount' in: target.
	state := self stateWith: #(  ).
	{
		(#superclass -> 'MCPWholeUpdateParent').
		(#traits -> #( 'TMCPWholeUpdateTrait' )) } do: [ :each |
			self
				assertRefused: (self update: {
							 each.
							 (#slots -> { (#rename -> { ('mcpWholeUpdateCount' -> 'renamed') } asDictionary) } asDictionary) })
				leaving: state
				with: #(  )
				saying:
					('Unable to change the definition of class MCPWholeUpdateTarget: Cannot rename accessor mcpWholeUpdateCount to renamed because {1} already defines renamed. Nothing was changed.'
						 format: { (each value isString
								  ifTrue: [ each value ]
								  ifFalse: [ each value first ]) }) ]
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAnAccessorIsNotRenamedToAnInheritedSelector [
	"Pharo warns at the setter, once the getter is renamed."

	| instances refusal state target |
	target := self createTargetWithSlots: #( mcpWholeUpdateCount ).
	self defineAccessorsOf: 'mcpWholeUpdateCount' in: target.
	instances := { (self instanceOf: target holding: { ('mcpWholeUpdateCount' -> 1) }) }.
	state := self stateWith: instances.
	refusal := 'Failed to rename slot mcpWholeUpdateCount to at in class MCPWholeUpdateTarget: Cannot rename accessor mcpWholeUpdateCount: to at: because Object already defines at:.'.
	self
		assertRefused: (self update: {
					 (#comment -> 'Counted.').
					 (#force -> true).
					 (#slots -> {
						  (#add -> #( 'extra' )).
						  (#rename -> { ('mcpWholeUpdateCount' -> 'at') } asDictionary) } asDictionary) })
		leaving: state
		with: instances
		saying: refusal , ' Nothing was changed.'.
	self
		assertRefused: (self update: { (#slots -> { (#rename -> { ('mcpWholeUpdateCount' -> 'at') } asDictionary) } asDictionary) })
		leaving: state
		with: instances
		saying: refusal
]

{ #category : 'tests - refused as a whole' }
MCPToolUpdateWholeClassTest >> testAnAccessorIsNotRenamedToOneRenamedAfterIt [
	"The renames of the class side follow those of the instance side. Once the first accessor has the name of the second, the senders of the two cannot be told apart."

	| state target |
	target := self
		          createClassNamed: 'MCPWholeUpdateTarget'
		          superclassName: 'Object'
		          slots: #( mcpWholeUpdateCount )
		          classSlots: #( mcpWholeUpdateTotal ).
	self defineAccessorsOf: 'mcpWholeUpdateCount' in: target.
	self defineAccessorsOf: 'mcpWholeUpdateTotal' in: target class.
	state := self stateWith: #(  ).
	self
		assertRefused: (self update: {
					 (#slots -> { (#rename -> { ('mcpWholeUpdateCount' -> 'mcpWholeUpdateTotal') } asDictionary) } asDictionary).
					 (#classSlots -> { (#rename -> { ('mcpWholeUpdateTotal' -> 'sum') } asDictionary) } asDictionary) })
		leaving: state
		with: #(  )
		saying:
		'Failed to rename slot mcpWholeUpdateCount to mcpWholeUpdateTotal in class MCPWholeUpdateTarget: Cannot rename accessor mcpWholeUpdateCount to mcpWholeUpdateTotal because the same call renames the accessor mcpWholeUpdateTotal of the other side. Rename that slot in a call of its own first. Nothing was changed.'.
	self assertCollection: target class localSelectors hasSameElements: #( #mcpWholeUpdateTotal #mcpWholeUpdateTotal: )
]

{ #category : 'tests - done as a whole' }
MCPToolUpdateWholeClassTest >> testEveryPartChangesOnAClassWithSubclassesAndInstances [
	"The parts of the definition change first and as one, then the slots that are renamed, then the comment. The class and its subclasses keep their methods, and every instance the value of each slot that is left, under its new name."

	| child grandchild instances target |
	self create: 'MCPWholeUpdateOldParent' under: 'Object' slots: #( old ).
	self createParentUsingATraitWithSlots: #( first shared ).
	target := self
		          createClassNamed: 'MCPWholeUpdateTarget'
		          superclassName: 'MCPWholeUpdateOldParent'
		          slots: #( gone shared kept named )
		          classSlots: #( goneClassSlot keptClassSlot ).
	child := self create: 'MCPWholeUpdateChild' under: 'MCPWholeUpdateTarget' slots: #( inChild ).
	grandchild := self create: 'MCPWholeUpdateGrandchild' under: 'MCPWholeUpdateChild' slots: #( inGrandchild ).
	self defineAccessorsOf: 'shared' in: target.
	self ensureMethodSource: 'everything ^ { shared. kept. named. inChild }' protocol: 'accessing' on: child.
	target instVarNamed: 'keptClassSlot' put: 7.
	instances := {
		             target.
		             child.
		             grandchild } collect: [ :each |
		             self instanceOf: each holding: (each allSlots collect: [ :slot | slot name -> (each name -> slot name) ]) ].
	self
		assert: (self update: {
					 (#superclass -> 'MCPWholeUpdateParent').
					 (#comment -> 'Changed as a whole.').
					 (#sharedVariables -> #( 'Limit' )).
					 (#classSlots -> {
						  (#remove -> #( 'goneClassSlot' )).
						  (#add -> #( 'newClassSlot' )) } asDictionary).
					 (#slots -> {
						  (#rename -> { ('named' -> 'renamed') } asDictionary).
						  (#add -> #( 'new' )).
						  (#remove -> #( 'gone' 'shared' )) } asDictionary) })
		says:
			#( 'Applied 9 updates to class MCPWholeUpdateTarget:' 'Reparented class MCPWholeUpdateTarget to superclass MCPWholeUpdateParent.'
			   'Removed slot gone from class MCPWholeUpdateTarget.' 'Removed slot shared from class MCPWholeUpdateTarget.'
			   'Removed class-side slot goneClassSlot from class MCPWholeUpdateTarget.'
			   'Added slot new to class MCPWholeUpdateTarget.' 'Added class-side slot newClassSlot to class MCPWholeUpdateTarget.'
			   'Replaced shared variables for class MCPWholeUpdateTarget.' 'Renamed slot named to renamed in class MCPWholeUpdateTarget.'
			   'Set comment for class MCPWholeUpdateTarget.' ).
	self assert: target superclass name equals: #MCPWholeUpdateParent.
	self assertCollection: target slotNames hasSameElements: #( #kept #new #renamed ).
	self
		assertCollection: (target classSide localSlots collect: [ :each | each name ])
		hasSameElements: #( #keptClassSlot #newClassSlot ).
	self assert: target classVarNames asArray equals: #( #Limit ).
	self assert: target comment equals: 'Changed as a whole.'.
	self assert: child superclass identicalTo: target.
	self assert: grandchild superclass identicalTo: child.
	self assert: (target instVarNamed: 'keptClassSlot') equals: 7.
	instances do: [ :each |
			| name |
			name := each class name.
			self assert: (each perform: #shared) equals: name -> #shared.
			self assert: (each instVarNamed: 'kept') equals: name -> #kept.
			self assert: (each instVarNamed: 'renamed') equals: name -> #named.
			self assert: (each instVarNamed: 'new') isNil ].
	self assert: (instances second perform: #everything) equals: {
			(#MCPWholeUpdateChild -> #shared).
			(#MCPWholeUpdateChild -> #kept).
			(#MCPWholeUpdateChild -> #named).
			(#MCPWholeUpdateChild -> #inChild) }.
	self assert: (instances third instVarNamed: 'inGrandchild') equals: #MCPWholeUpdateGrandchild -> #inGrandchild
]

{ #category : 'private' }
MCPToolUpdateWholeClassTest >> update: someAssociations [
	"The answer of class_update for the target, given the other arguments."

	^ self callToolNamed: 'class_update' withArguments: ({ (#name -> 'MCPWholeUpdateTarget') } , someAssociations) asDictionary
]

{ #category : 'private - reading' }
MCPToolUpdateWholeClassTest >> valuesIn: anObject [

	^ anObject class allSlots collect: [ :each | each name -> (each read: anObject) ] as: Array
]
