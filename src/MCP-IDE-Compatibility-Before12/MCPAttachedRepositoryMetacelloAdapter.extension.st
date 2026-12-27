Extension { #name : 'MCPAttachedRepositoryMetacelloAdapter' }

{ #category : '*MCP-IDE-Compatibility-Before12' }
MCPAttachedRepositoryMetacelloAdapter >> goferReferences [
	"Before Pharo 12, Metacello picks a package among the references a repository answers for all it holds, then asks for its version by name. They are those my project version's commit holds: Iceberg's method checks that version out to list the packages of the working copy."

	| names references |
	names := self commit packageNames asSet
		         addAll: self repository workingCopy packageNames;
		         yourself.
	references := OrderedCollection new.
	names do: [ :each |
		(self versionOfPackageNamed: each) ifNotNil: [ :version |
			references add: (GoferResolvedReference name: version info name repository: self) ] ].
	^ references
]
