Extension { #name : 'MCPCreateClassCommand' }

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPCreateClassCommand >> buildClass [
	"Before Pharo 12, a class is filed under a category that names its package and its tag together, and that names an existing package when one is a prefix of it. The package is registered first, so that the class lands in it. The installer is given the whole definition at once: Pharo 9's fluid builder builds it as soon as it is given the package, and has no class slots or traits."

	self packageOrganizer ensurePackage: self packageName.
	^ ShiftClassInstaller make: [ :builder |
		  builder name: self className asSymbol.
		  self superclassName = 'Trait'
			  ifTrue: [ builder beTrait ]
			  ifFalse: [ builder superclass: self superclass ].
		  builder
			  slots: self slots;
			  category: (self tag
					   ifNil: [ self packageName ]
					   ifNotNil: [ :aTag | '{1}-{2}' format: { self packageName. aTag } ]).
		  self classSlots ifNotEmpty: [ builder classSlots: self classSlots ].
		  self traits ifNotEmpty: [
			  | composition |
			  composition := self resolvedTraits asTraitComposition.
			  builder
				  traitComposition: composition;
				  classTraitComposition: composition classComposition ].
		  self sharedVariables ifNotEmpty: [ builder sharedVariables: self sharedVariables ].
		  self sharedPools ifNotEmpty: [
			  builder sharedPools: (' ' join: ((self resolvedSharedPoolsNamed: self sharedPools) collect: [ :pool | pool name ])) ].
		  self layout ifNotNil: [ :layoutName | builder layoutClass: (self resolvedLayoutClassNamed: layoutName) ] ]
]
