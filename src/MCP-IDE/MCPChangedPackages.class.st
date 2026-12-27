"
I hold the names of the packages that had unsaved changes in the image when the code of an evaluate call began.

A load marks a package as changed when another package takes a class from it. When Monticello then warns that loading the marked package would lose changes, I tell that mark from work done before the call, which the load must not replace. Outside of an evaluation I hold nothing, and every mark counts as work.

	MCPChangedPackages noteDuring: [ MCPChangedPackages mayHoldWork: aPackage ]
"
Class {
	#name : 'MCPChangedPackages',
	#superclass : 'DynamicVariable',
	#category : 'MCP-IDE-Utilities',
	#package : 'MCP-IDE',
	#tag : 'Utilities'
}

{ #category : 'testing' }
MCPChangedPackages class >> mayHoldWork: aMonticelloPackage [
	"Whether the package had unsaved changes before the evaluation. Without an evaluation, nothing says that it had none."

	^ self value isNil or: [ self value includes: aMonticelloPackage name asString ]
]

{ #category : 'private' }
MCPChangedPackages class >> namesNow [
	"Older versions name the message that answers all the working copies otherwise; the registry has them on every version."

	^ MCWorkingCopy registry values select: [ :each | each modified ] thenCollect: [ :each | each package name asString ]
]

{ #category : 'executing' }
MCPChangedPackages class >> noteDuring: aBlock [

	^ self value: self namesNow during: aBlock
]
