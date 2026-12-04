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
MCPRuleCacheResetTest >> testChangingAMethodOfEveryRuleDropsTheRulesRenrakuKeeps [
	"ReAbstractRule's methods are every rule's."

	| method kept |
	method := self class >> #testChangingAMethodOfEveryRuleDropsTheRulesRenrakuKeeps.
	kept := ReRuleManager managerFor: method.
	[
		ReAbstractRule compile: 'ruleCacheResetProbe ^ 1' classified: '*MCP-Tests'.
		self deny: (ReRuleManager managerFor: method) identicalTo: kept ] ensure: [ ReAbstractRule removeSelector: #ruleCacheResetProbe ]
]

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

{ #category : 'tests' }
MCPRuleCacheResetTest >> testChangingATraitMethodOfARuleDropsTheRulesRenrakuKeeps [
	"MCP's rules use TMCPAgentRule, whose methods are theirs."

	| method kept |
	method := self class >> #testChangingATraitMethodOfARuleDropsTheRulesRenrakuKeeps.
	kept := ReRuleManager managerFor: method.
	[
		TMCPAgentRule compile: 'ruleCacheResetProbe ^ 1' classified: '*MCP-Tests'.
		self deny: (ReRuleManager managerFor: method) identicalTo: kept ] ensure: [ TMCPAgentRule removeSelector: #ruleCacheResetProbe ]
]
