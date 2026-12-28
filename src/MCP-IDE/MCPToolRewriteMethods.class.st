"
Mass-updates methods by applying Smalltalk AST rewrite rules in a method scope.

It is a method-scoped command tool, not a search tool: it previews the ordered rewrite changes, and applies them when asked. A scope is required, so rewriting the whole image is not something a caller can ask for by leaving an argument out.
"
Class {
	#name : 'MCPToolRewriteMethods',
	#superclass : 'MCPTool',
	#traits : 'TMCPMethodTool',
	#category : 'MCP-IDE-Tools',
	#package : 'MCP-IDE',
	#tag : 'Tools'
}

{ #category : 'metadata' }
MCPToolRewriteMethods class >> groupName [

	^ self methodsGroupName
]

{ #category : 'metadata' }
MCPToolRewriteMethods class >> toolName [

	^ 'method_rewrite'
]

{ #category : 'metadata' }
MCPToolRewriteMethods >> buildInputSchema [

	^ MCPStructureInputSchema properties: self rewriteInputProperties required: #( 'scope' )
]

{ #category : 'private - results' }
MCPToolRewriteMethods >> changeDataFor: changes includeSources: aBoolean [
	"Each change as the answer names it, with the sources it replaces and writes when aBoolean says so."

	^ changes collect: [ :each | (MCPMethodRewriteChangeInfo fromChange: each includeSources: aBoolean) asDictionary ] as: Array
]

{ #category : 'testing' }
MCPToolRewriteMethods >> changesCode [

	^ true
]

{ #category : 'private - results' }
MCPToolRewriteMethods >> dataForChanges: changeData of: count applied: apply scopeQuery: aScopeQuery [
	"Whether the changes were applied, how many there are and how many were applied, the scope as read, and the changes of this page."

	| data |
	data := Dictionary new.
	data at: #apply put: apply.
	data at: #changeCount put: count.
	data at: #appliedCount put: (apply
			 ifTrue: [ count ]
			 ifFalse: [ 0 ]).
	data at: #scope put: aScopeQuery asDictionary.
	data at: #changes put: changeData.
	^ data
]

{ #category : 'metadata' }
MCPToolRewriteMethods >> defaultPageLimit [
	"A preview carries the sources of each change, so a page holds as many as a page of critique hits."

	^ 20
]

{ #category : 'metadata' }
MCPToolRewriteMethods >> description [

	^ 'Preview or apply Smalltalk AST pattern rewrites within scoped methods. Write the patterns, or name rewrite rule classes whose patterns to apply. Smalltalk AST pattern syntax, not regex.'
]

{ #category : 'executing' }
MCPToolRewriteMethods >> executeWithRequest: request [

	^ self executeRequest: request do: [ self rewriteWith: request ]
]

{ #category : 'private - results' }
MCPToolRewriteMethods >> keysStatedInSummary [
	"The summary already reads 'Previewed 20 of 46 method rewrite changes in package Zoo-Animals. Next page: offset 20.'"

	^ #( apply appliedCount changeCount nextOffset scope )
]

{ #category : 'private - results' }
MCPToolRewriteMethods >> methodReferencesForChanges: changes [
	"Each method the changes would rewrite, named once, in order."

	^ (changes collect: [ :each | self methodReferenceForBehavior: each changeClass selector: each selector ] as: Set) asArray sort
]

{ #category : 'private - schema' }
MCPToolRewriteMethods >> rewriteInputProperties [
	"Unlike the searching tools, this one requires a scope: rewriting whatever the whole image happens to match is never what a caller means."

	^ {
		  self rewriteRulesSchemaProperty.
		  self rewriteRuleClassesSchemaProperty.
		  (self booleanSchemaPropertyNamed: 'confirm' description: 'False previews; true performs.' default: false).
		  (self methodSearchScopeSchemaProperty
			   description:
				   'What to rewrite. Give several entries and everything any of them selects is covered. Required: there is no rewriting the whole image.';
			   yourself).
		  self offsetInputProperty }
]

{ #category : 'private - schema' }
MCPToolRewriteMethods >> rewriteRuleClassesSchemaProperty [

	^ MCPStructureProperties new
		  name: 'ruleClasses';
		  type: 'array';
		  description: 'Rewrite rules to apply, subclasses of ReNodeRewriteRule.';
		  items: (MCPStructureProperties new
				   type: 'string';
				   description: 'One rule class name.';
				   yourself);
		  yourself
]

{ #category : 'private - schema' }
MCPToolRewriteMethods >> rewriteRuleSchema [

	^ MCPStructureProperties new
		  type: 'object';
		  description: 'Rewrite rule.';
		  properties: {
				  (self schemaPropertyNamed: 'name' type: 'string' description: 'Name for this rule in the results.').
				  ((self
					    schemaPropertyNamed: 'match'
					    type: 'string'
					    description:
						    'Pattern the code must match. Metavariables start with a backquote: `x matches a variable, `@x any expression.')
					   minLength: 1;
					   yourself).
				  ((self
					    schemaPropertyNamed: 'replacement'
					    type: 'string'
					    description: 'Pattern the matched code becomes. Reuse the metavariable names from match.')
					   minLength: 1;
					   yourself).
				  (self
					   booleanSchemaPropertyNamed: 'isForMethod'
					   description: 'Match the whole method rather than an expression inside it.'
					   default: false) };
		  required: #( 'match' 'replacement' );
		  additionalProperties: false;
		  yourself
]

{ #category : 'private - arguments' }
MCPToolRewriteMethods >> rewriteRulesFrom: request [
	"The patterns the call wrote, then the rule classes it named, numbered in that order."

	| ruleClassNames ruleObjects rules |
	ruleObjects := request arrayArgumentNamed: 'rules'.
	ruleClassNames := request stringCollectionArgumentNamed: 'ruleClasses'.
	(ruleObjects isEmpty and: [ ruleClassNames isEmpty ]) ifTrue: [
			MCPCommandError
				signalErrorCode: #RewriteRulesRequired
				message: 'method_rewrite requires rules, ruleClasses, or both.'
				details: Dictionary new ].
	rules := OrderedCollection new.
	ruleObjects doWithIndex: [ :eachRule :index |
		rules add: (MCPMethodRewriteRuleSpec fromDictionary: eachRule request: request index: index) ].
	ruleClassNames do: [ :eachName | rules add: (MCPMethodRewriteNamedRuleSpec named: eachName index: rules size + 1) ].
	^ rules
]

{ #category : 'private - schema' }
MCPToolRewriteMethods >> rewriteRulesSchemaProperty [

	^ (self
		   schemaPropertyNamed: 'rules'
		   type: 'array'
		   description:
			   'The patterns to rewrite with, each a match pattern and what it becomes. They are applied in order, then again to what they produced until nothing more matches.')
		  minItems: 1;
		  items: self rewriteRuleSchema;
		  yourself
]

{ #category : 'executing' }
MCPToolRewriteMethods >> rewriteWith: request [
	"Preview or apply the rules in the scope the call names. A preview exists to show what would change, so it carries the sources, a page at a time, described before anything is applied. An apply has already changed them and cannot be repeated for a next page, so it names the first page of them and counts the rest. A trait's method is rewritten where the trait defines it, so the copies in scope are left out and named. So are the methods in which a cascade could not hold what a rule puts in place of one of its messages."

	| apply changes data offset page rewrite rules scopeQuery skippedTraitMethods |
	rules := self rewriteRulesFrom: request.
	apply := request booleanArgumentOrDefaultNamed: 'confirm'.
	scopeQuery := self methodScopeQueryFromRequest: request.
	scopeQuery requireCompleteScope.
	apply ifTrue: [ self validateExplicitApplyScope: scopeQuery rules: rules ].
	rewrite := MCPRewriteMethodsCommand rules: rules scopeQuery: scopeQuery.
	changes := rewrite execute.
	offset := apply
		          ifTrue: [ 0 ]
		          ifFalse: [ (request integerArgumentOrDefaultNamed: 'offset') min: changes size ].
	page := changes copyFrom: offset + 1 to: (offset + self defaultPageLimit min: changes size).
	data := self
		        dataForChanges: (self changeDataFor: page includeSources: apply not)
		        of: changes size
		        applied: apply
		        scopeQuery: scopeQuery.
	(apply not and: [ offset + page size < changes size ]) ifTrue: [ data at: #nextOffset put: offset + page size ].
	skippedTraitMethods := self methodReferencesForChanges: rewrite skippedTraitChanges.
	skippedTraitMethods ifNotEmpty: [ data at: #skippedTraitMethods put: skippedTraitMethods ].
	rewrite methodsWithCascades ifNotEmpty: [ :skipped |
			data
				at: #skippedCascadeMethods
				put: (skipped collect: [ :each | self methodReferenceForBehavior: each key selector: each value ] as: Array) sort ].
	"Checking skipped trait methods can also refuse the request."
	apply ifTrue: [ rewrite applyChanges: changes ].
	^ self successResultText: (self successSummaryForData: data scopeQuery: scopeQuery) data: data
]

{ #category : 'private - results' }
MCPToolRewriteMethods >> successSummaryForData: data scopeQuery: aScopeQuery [
	"Previewed 2 method rewrite changes in package Zoo-Animals., naming where it looked as a search does; Previewed 20 of 46 when the preview holds a page, with where the next one starts; Applied 46, naming the first 20. The scope must name only what exists, so its phrase holds every name."

	| apply count shown scopePhrase |
	apply := data at: #apply.
	count := data at: #changeCount.
	shown := (data at: #changes) size.
	scopePhrase := aScopeQuery scopePhrase.
	^ String streamContents: [ :stream |
			  stream nextPutAll: (apply
					   ifTrue: [ 'Applied ' ]
					   ifFalse: [ 'Previewed ' ]).
			  (apply not and: [ shown < count ]) ifTrue: [
					  stream
						  print: shown;
						  nextPutAll: ' of ' ].
			  stream nextPutAll: (self textForCount: count noun: 'method rewrite change').
			  scopePhrase ifNotNil: [
					  stream
						  nextPutAll: ' in ';
						  nextPutAll: scopePhrase ].
			  (apply and: [ shown < count ]) ifTrue: [
					  stream
						  nextPutAll: ', naming the first ';
						  print: shown ].
			  stream nextPut: $..
			  data at: #skippedTraitMethods ifPresent: [ :skipped |
					  skipped size = 1
						  ifTrue: [ stream nextPutAll: ' Skipped 1 method installed from a trait.' ]
						  ifFalse: [
								  stream
									  nextPutAll: ' Skipped ';
									  print: skipped size;
									  nextPutAll: ' methods installed from traits.' ] ].
			  data at: #skippedCascadeMethods ifPresent: [ :skipped |
					  stream
						  nextPutAll: ' Left cascades as they are in ';
						  nextPutAll: (self textForCount: skipped size noun: 'method');
						  nextPutAll: ': a replacement was not a message to the receiver of the cascade.' ].
			  data at: #nextOffset ifPresent: [ :next |
					  stream
						  nextPutAll: ' Next page: offset ';
						  print: next;
						  nextPut: $. ] ]
]

{ #category : 'metadata' }
MCPToolRewriteMethods >> title [

	^ 'Rewrite Methods'
]

{ #category : 'private - validation' }
MCPToolRewriteMethods >> validateExplicitApplyScope: aScopeQuery rules: rules [
	"Rewriting every method in the image is not something a caller should be able to ask for by leaving an argument out. Naming the packages says it on purpose."

	| details |
	aScopeQuery usesImplicitImageScope ifFalse: [ ^ self ].
	details := Dictionary new.
	details at: #confirm put: true.
	details at: #scope put: aScopeQuery asDictionary.
	details at: #rules put: (rules collect: [ :each | each asDictionary ] as: Array).
	MCPCommandError
		signalErrorCode: #RewriteApplyRequiresExplicitScope
		message: 'Applying method_rewrite needs a scope. Name packages, classes, subclassesOf or superclassesOf.'
		details: details
]
