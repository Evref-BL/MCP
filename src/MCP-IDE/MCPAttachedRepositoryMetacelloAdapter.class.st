"
The Metacello adapter of an MCPAttachedRepository.

Metacello reads my packages from the working copy, so the clone must be at the commit my project version names. A clone already at that commit is left as it is, on its branch if it is on one; a clone elsewhere is checked out, unless it has uncommitted changes, which the checkout would discard: that is refused with IceCheckoutConflictError.
"
Class {
	#name : 'MCPAttachedRepositoryMetacelloAdapter',
	#superclass : 'IceMetacelloRepositoryAdapter',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'private' }
MCPAttachedRepositoryMetacelloAdapter >> checkOutProjectVersion [
	"Metacello reads my packages from the working copy, so the clone must be at the commit my project version names. A clone already at that commit is left as it is, on its branch if it is on one. Checking out over uncommitted changes would discard them: that is refused"

	| commitish |
	commitish := self repository commitishNamed: projectVersion.
	commitish commit = self repository headCommit ifTrue: [ ^ self ].
	self repository hasUncommittedFileChanges ifTrue: [
			IceCheckoutConflictError signal: ('{1} has uncommitted changes in {2}, which checking out {3} would discard' format: {
						 self repository name.
						 self repository location fullName.
						 projectVersion }) ].
	commitish checkoutWithStrategy: IceCheckoutDoNotLoadPackages new
]

{ #category : 'fetching' }
MCPAttachedRepositoryMetacelloAdapter >> fetchPackageNamed: aString [
	"The fetch operation just makes sure we have the correct version in disk"

	self checkOutProjectVersion
]

{ #category : 'accessing' }
MCPAttachedRepositoryMetacelloAdapter >> packageNamed: aName ifPresent: presentBlock ifAbsent: absentBlock [

	| package |
	self checkOutProjectVersion.
	package := self repository workingCopy packageNamed: aName ifAbsent: [ ^ absentBlock value ].
	^ presentBlock value: package latestVersion mcVersion
]
