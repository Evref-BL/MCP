"
A scope that names nothing, as one over the whole image, in an image of one class: what a run over the image answers is tested without running over it.

```
MCPOneClassImageScopeQuery new onlyClass: MCPToolRunCritiques
```
"
Class {
	#name : 'MCPOneClassImageScopeQuery',
	#superclass : 'MCPCompiledMethodScopeQuery',
	#instVars : [
		'onlyClass'
	],
	#category : 'MCP-Tests-Support',
	#package : 'MCP-Tests',
	#tag : 'Support'
}

{ #category : 'private - scope' }
MCPOneClassImageScopeQuery >> allBehaviors [

	^ {
		  onlyClass.
		  onlyClass classSide }
]

{ #category : 'accessing' }
MCPOneClassImageScopeQuery >> onlyClass: aClass [

	onlyClass := aClass
]
