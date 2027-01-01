"
When a method is told that only PharoBackwardCompatibility implements what it sends. The tests make a package named as one of the library and give it a method, since what the library holds depends on the version of Pharo.
"
Class {
	#name : 'MCPBackportedSendRuleTest',
	#superclass : 'MCPTestCase',
	#category : 'MCP-Tests-Critiques',
	#package : 'MCP-Tests',
	#tag : 'Critiques'
}

{ #category : 'tests' }
MCPBackportedSendRuleTest >> testAMessageAnotherPackageImplementsTooIsLeftAlone [

	self withProbeDo: [ :probe |
			probe compile: 'mcpBackportedProbe ^ 2' classified: 'probing'.
			self assertEmpty: (self titlesFor: #sendsIt) ]
]

{ #category : 'tests' }
MCPBackportedSendRuleTest >> testAMessageOnlyTheLibraryImplementsIsNamed [

	self withProbeDo: [ :probe |
			| titles |
			titles := self titlesFor: #sendsIt.
			self assert: titles size equals: 1.
			self assert: (titles first beginsWith: '[mcpBackportedProbe] Only PharoBackwardCompatibility').
			self assertEmpty: (self titlesFor: #sendsAnother) ]
]

{ #category : 'tests' }
MCPBackportedSendRuleTest >> testAProjectThatLoadsTheLibraryIsLeftAlone [
	"Its baseline names the library, or a project whose baseline does."

	| source |
	source := 'baseline: spec
	<baseline>
	spec for: #common do: [ spec baseline: ''{1}''; package: ''MCPBackportProject'' ]'.
	self withProbeDo: [ :probe |
			self
				withClassNamed: 'BaselineOfMCPBackportProbe'
				superclassName: 'BaselineOf'
				inPackageNamed: 'BaselineOfMCPBackportProbe'
				do: [ :baseline |
						baseline compile: (source format: { 'JRPC' }) classified: 'baselines'.
						self assert: (self titlesFor: #sendsIt) size equals: 1.
						#( 'PharoBackwardCompatibility' 'MCP' ) do: [ :project |
								baseline compile: (source format: { project }) classified: 'baselines'.
								self assertEmpty: (self titlesFor: #sendsIt) ] ] ]
]

{ #category : 'tests' }
MCPBackportedSendRuleTest >> testCompilingSaysIt [

	self assert: (MCPToolCompileMethod new allowedNonErrorCritiqueRuleClasses includes: MCPBackportedSendRule)
]

{ #category : 'tests' }
MCPBackportedSendRuleTest >> testTheLibraryItselfIsLeftAlone [

	self withProbeDo: [ :probe |
			(self classNamed: 'MCPBackportLibraryProbe') compile: 'sendsIt ^ self mcpBackportedProbe' classified: 'probing'.
			self assert: (MCPBackportedSendRule new isLibraryLoadedByProjectOf: (self classNamed: 'MCPBackportLibraryProbe') package) ]
]

{ #category : 'helpers' }
MCPBackportedSendRuleTest >> titlesFor: aSelector [
	"What the rule says of that method of the probe."

	| titles |
	titles := OrderedCollection new.
	MCPAgentCritiquing value: true during: [
			MCPBackportedSendRule new
				check: (self classNamed: 'MCPBackportProbe') >> aSelector
				forCritiquesDo: [ :critique | titles add: critique title ] ].
	^ titles asArray
]

{ #category : 'helpers' }
MCPBackportedSendRuleTest >> withClassNamed: aClassName superclassName: aSuperclassName inPackageNamed: aPackageName do: aBlock [

	[
		aBlock value: (self buildClassWith: ((self classCreationNamed: aClassName superclassName: aSuperclassName)
					  packageName: aPackageName;
					  tag: 'Generated';
					  yourself)) ] ensure: [
			self removeClassNamed: aClassName.
			self removePackageNamed: aPackageName ]
]

{ #category : 'helpers' }
MCPBackportedSendRuleTest >> withProbeDo: aBlock [
	"A class of a project of its own, which sends a message of the library and one of Pharo."

	self
		withClassNamed: 'MCPBackportLibraryProbe'
		superclassName: 'Object'
		inPackageNamed: 'PharoBackwardCompatibility-MCPProbe'
		do: [ :library |
				library compile: 'mcpBackportedProbe ^ 1' classified: 'probing'.
				self
					withClassNamed: 'MCPBackportProbe'
					superclassName: 'Object'
					inPackageNamed: 'MCPBackportProject'
					do: [ :probe |
							probe
								compile: 'sendsIt ^ self mcpBackportedProbe' classified: 'probing';
								compile: 'sendsAnother ^ self printString' classified: 'probing'.
							aBlock value: probe ] ]
]
