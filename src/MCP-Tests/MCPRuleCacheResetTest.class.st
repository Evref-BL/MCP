"
Whether the rules Renraku keeps are made again when a rule's method changes.
"
Class {
	#name : 'MCPRuleCacheResetTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Critiques',
	#package : 'MCP-Tests',
	#tag : 'Critiques'
}

{ #category : 'tests' }
MCPRuleCacheResetTest >> testChangingARuleMethodDropsTheRulesRenrakuKeeps [
	"The probe is an extension of this package, so the rule's own package is left as it was."

	| method kept |
	method := self class >> #testChangingARuleMethodDropsTheRulesRenrakuKeeps.
	kept := ReRuleManager managerFor: method.
	[
		MCPDenyRule compile: 'ruleCacheResetProbe ^ 1' classified: '*MCP-Tests'.
		self deny: (ReRuleManager managerFor: method) identicalTo: kept ] ensure: [ MCPDenyRule removeSelector: #ruleCacheResetProbe ]
]
