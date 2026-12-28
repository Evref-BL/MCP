"
MCP's own methods as they are when a call begins, for a call that may load another version of MCP over them.

Such a call goes on in the methods it began in, and they send messages that the version loaded may have renamed or removed. The evaluator then runs the method that was there, so the call ends and answers what it did, rather than fail once everything is loaded.

	evaluator := MCPRunningCode new evaluator.
	evaluator value: [ (MCPReloadRepositoryCommand repository: aRepository) execute ]

A handler of every exception hides the evaluator around it, so each has its own evaluator inside it: MCP one for the calls that change code, and a tool that loads code one for that work.

Only messages not understood are answered so. A method the load changed is the new one from then on, and a class it removed makes no new instance.
"
Class {
	#name : 'MCPRunningCode',
	#superclass : 'Object',
	#category : 'MCP-Server',
	#package : 'MCP',
	#tag : 'Server'
}

{ #category : 'evaluating' }
MCPRunningCode >> evaluator [
	"A block that evaluates the block it is given, and answers a message that MCP understood when I was asked for it, and no longer does, by the method it had. It sends no message of mine, because the version loaded may lack my class. It evaluates that method in turn, which may send others that are gone."

	| evaluator methods |
	methods := self methodsByClass.
	evaluator := [ :aBlock |
		             aBlock
			             on: MessageNotUnderstood
			             do: [ :error |
					             | method selector |
					             selector := error message selector.
					             error receiver class withAllSuperclasses do: [ :each |
						             method ifNil: [ method := (methods at: each ifAbsent: [ Dictionary new ]) at: selector ifAbsent: [ nil ] ] ].
					             method
						             ifNil: [ error pass ]
						             ifNotNil: [
						             error resume:
							             (evaluator value: [ method valueWithReceiver: error receiver arguments: error message arguments ]) ] ] ].
	^ evaluator
]

{ #category : 'private' }
MCPRunningCode >> methodsByClass [
	"By the class itself: one that the load removes gets another name."

	| methods |
	methods := IdentityDictionary new.
	self packages do: [ :package |
			package methods do: [ :method |
				(methods at: method methodClass ifAbsentPut: [ IdentityDictionary new ]) at: method selector put: method ] ].
	^ methods
]

{ #category : 'private' }
MCPRunningCode >> packages [

	^ self packageOrganizer packages select: [ :each | each name beginsWith: 'MCP' ]
]
