"
Whether the critiques computed in this process are for an agent, which MCP's own rules answer and nobody else's.

method_compile and critique_run set it while they critique. Calypso, Iceberg and the critique browser critique in processes of their own, where it is false, so MCP's rules say nothing to a person. Everything else Renraku decides as for any rule: whether the rule is on, and the false positives and forced rules a manifest declares.
"
Class {
	#name : 'MCPAgentCritiquing',
	#superclass : 'DynamicVariable',
	#category : 'MCP-IDE-Critiques',
	#package : 'MCP-IDE',
	#tag : 'Critiques'
}

{ #category : 'rationale' }
MCPAgentCritiquing class >> rationaleFor: aRule [
	"Why a critique of aRule asks for a change, told to an agent: the rationale of one of MCP's own rules, which answer an agent only and say in one line what to do instead, and nil for any other rule. Pharo's rules explain themselves to a person, in the critique browser, and not all of them are Renraku rules: Pharo still runs the subclasses of RBLintRule, so nothing is asked of a rule that is not MCP's."

	^ (TMCPAgentRule users anySatisfy: [ :each | aRule class includesBehavior: each ]) ifTrue: [ aRule class rationale ]
]

{ #category : 'accessing' }
MCPAgentCritiquing >> default [

	^ false
]
