"
Where each method of a Tonel file ends up when the file takes the order of another one.
"
Class {
	#name : 'MCPTonelFileTest',
	#superclass : 'TestCase',
	#category : 'MCP-Tests-Utilities',
	#package : 'MCP-Tests',
	#tag : 'Utilities'
}

{ #category : 'helpers' }
MCPTonelFileTest >> sourceWithMethods: methods [
	"A class file as Tonel writes it. Each method is its header with its body."

	^ String streamContents: [ :stream |
			  stream << '"
A comment with a { and an ""end"".
"
Class {
	#name : ''Foo'',
	#superclass : ''Object''
}
'.
			  methods associationsDo: [ :each |
					  stream << '
{ #category : ''accessing'' }
' << each key << ' [

	' << each value << '
]
' ] ]
]

{ #category : 'tests' }
MCPTonelFileTest >> testATonelMethodInAStringIsNoMethod [
	"It goes from one method to another here. Taken for a method, it would be cut out of the string."

	| text |
	text := '''
{ #category : ''''accessing'''' }
Foo >> x [
]
'''.
	self
		assert: (self
				 write: {
						 ('Foo >> a' -> '^ 1').
						 ('Foo >> b' -> text).
						 ('Foo >> c' -> '^ 3') }
				 inOrderOf: {
						 ('Foo >> c' -> '^ 3').
						 ('Foo >> a' -> text).
						 ('Foo >> b' -> '^ 2') })
		equals: (self sourceWithMethods: {
					 ('Foo >> c' -> '^ 3').
					 ('Foo >> a' -> '^ 1').
					 ('Foo >> b' -> text) })
]

{ #category : 'tests' }
MCPTonelFileTest >> testItSaysTheNameItDefines [

	#( 'Class { #name : ''Foo'' }' 'Extension { #name : #Foo }' '"A comment" Trait { #name : ''Foo'' }' ) do: [ :each |
		self assert: (MCPTonelFile fromString: each) definedName equals: 'Foo' ].
	self assert: (MCPTonelFile fromString: 'Class { #superclass : ''Object'' }') definedName isNil
]

{ #category : 'tests' }
MCPTonelFileTest >> testMethodsKeepTheOrderTheyHad [

	self
		assert: (self
				 write: {
						 ('Foo class >> new' -> '^ 0').
						 ('Foo >> a: anInteger' -> '^ 1').
						 ('Foo >> new' -> '^ 22') }
				 inOrderOf: {
						 ('Foo >> new' -> '^ 2').
						 ('Foo >> gone' -> '^ 3').
						 ('Foo >> a: x' -> '^ 1').
						 ('Foo class >> new' -> '^ 0') })
		equals: (self sourceWithMethods: {
					 ('Foo >> new' -> '^ 22').
					 ('Foo >> a: anInteger' -> '^ 1').
					 ('Foo class >> new' -> '^ 0') })
]

{ #category : 'tests' }
MCPTonelFileTest >> testNewMethodsFollowTheOneTheyAreWrittenAfter [

	| sourceOf written |
	sourceOf := [ :names | names collect: [ :each | 'Foo >> ' , each asString -> '^ 1' ] as: Array ].
	written := sourceOf value: 'abcde'.
	{
		('be' -> 'abcde').
		('eb' -> 'aebcd') } do: [ :each |
			self
				assert: (self write: written inOrderOf: (sourceOf value: each key))
				equals: (self sourceWithMethods: (sourceOf value: each value)) ]
]

{ #category : 'tests' }
MCPTonelFileTest >> testOtherTextIsNoFile [

	{
		''.
		'<<<<<<< HEAD'.
		((self sourceWithMethods: { ('Foo >> a' -> '^ 1') }) , 'Foo >> b').
		(self sourceWithMethods: {
				 ('Foo >> a: x' -> '^ 1').
				 ('Foo >> a: y' -> '^ 2') }) } do: [ :each | self assert: (MCPTonelFile fromString: each) isNil description: each ]
]

{ #category : 'helpers' }
MCPTonelFileTest >> write: written inOrderOf: held [

	^ (MCPTonelFile fromString: (self sourceWithMethods: written)) contentsInOrderOf:
		  (MCPTonelFile fromString: (self sourceWithMethods: held))
]
