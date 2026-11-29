"
I check the overrides of `SmalltalkImage>>#specialSelectorIndexOrNil:` and, in Pharo 15 and later, `SystemNavigation>>#allReferencesTo:`: they answer what Pharo's code answers, which they run with `VMPrimitiveOverrides hidden: true`. The index of every special selector, of every slot of the Array of the special selectors (their argument counts among them), of selectors of the image, of random symbols and of objects that are no selectors (Strings equal to special selectors, numbers, nil, classes); the methods that refer to them, in the same order, in a few classes (`thoroughWhichMethodsReferTo:`) and in the whole image (`allSendersOf:`, `allReferencesTo:`, `allCallsOn:`, `allReferencesTo:do:`), for special selectors, inlined selectors, selectors in literal Arrays, in pragmas and as pragma arguments, in blocks and clean blocks (my methods of the category `fixtures`), bindings of classes, globals and class variables, numbers and Strings; in Pharo 15, a selector that the package of my class scopes (`Package>>#visibleSelectorForSymbol:` answers a `ScopedSelector` for it there, so that Pharo's code looks for that object in the methods of my class). No plugin is needed: the overrides use primitive 132 (`instVarsInclude:`), which every VM has. Loading them leaves `VMPrimitiveOverrides lookupChecks` set on a VM whose UtilsPlugin has the lookups (`testLookupChecksKept`).
"
Class {
	#name : 'VMPrimitiveOverridesSpecialSelectorTest',
	#superclass : 'TestCase',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesSpecialSelectorTest >> answerOf: aBlock [
	"{ #value. the answer } or { #error. the class of the error }"

	^ [ { #value. aBlock value } ]
		  on: Error
		  do: [ :error | { #error. error class } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSpecialSelectorTest >> assertReferencesTo: aLiteral [
	"The methods of the image that refer to aLiteral, by each search, are those of Pharo's code, identical, in the same order"

	| navigation |
	navigation := SystemNavigation default.
	{
		[ navigation allReferencesTo: aLiteral ].
		[ navigation allReferencesTo: aLiteral in: self classesOfTheSearches ].
		[ | found | found := OrderedCollection new. navigation allReferencesTo: aLiteral do: [ :each | found add: each ]. found ] }
		doWithIndex: [ :search :index |
			self
				assert: (self same: (self answerOf: search) as: (self pharo: [ self answerOf: search ]))
				description: [ 'search ' , index printString , ' of ' , aLiteral printString ] ].
	aLiteral isSymbol ifTrue: [
		{
			[ navigation allSendersOf: aLiteral ].
			[ Collection allCallsOn: aLiteral ].
			[ OrderedCollection allLocalCallsOn: aLiteral ] } doWithIndex: [ :search :index |
				self
					assert: (self same: (self answerOf: search) as: (self pharo: [ self answerOf: search ]))
					description: [ 'search of senders ' , index printString , ' of ' , aLiteral printString ] ] ]
]

{ #category : 'data' }
VMPrimitiveOverridesSpecialSelectorTest >> classesOfTheSearches [
	"Classes and metaclasses whose methods send the special selectors, and my class"

	^ ({ Object. ProtoObject. OrderedCollection. Dictionary. Interval. String. Symbol. SmallInteger. Float. Point. Rectangle. Behavior. CompiledCode. CompiledMethod. ReadStream. WriteStream. BlockClosure. self class }
		   flatCollect: [ :class | { class. class class } ]) asArray
]

{ #category : 'fixtures' }
VMPrimitiveOverridesSpecialSelectorTest >> fixtureCleanBlock [
	"A clean block that sends the special selector #+ and the selector #vmpoFixtureInCleanBlock: (Pharo 14 and later make it a CleanBlockClosure literal, earlier ones a full block)"

	<compilerOptions: #( + optionCleanBlockClosure )>
	^ [ :x | (x + 1) vmpoFixtureInCleanBlock: 2 ]
]

{ #category : 'fixtures' }
VMPrimitiveOverridesSpecialSelectorTest >> fixtureFullBlock [
	"A block on self that sends the special selector #value: and the selector #vmpoFixtureInBlock"

	^ [ self value: self vmpoFixtureInBlock ]
]

{ #category : 'fixtures' }
VMPrimitiveOverridesSpecialSelectorTest >> fixtureLiterals [
	"Selectors in literal Arrays, nested, among them the special #x and the inlined #ifTrue:, a String and a number"

	^ #( #vmpoFixtureInArray #( #x #( #ifTrue: #vmpoFixtureNested ) ) 'vmpoFixtureString' 424242 )
]

{ #category : 'fixtures' }
VMPrimitiveOverridesSpecialSelectorTest >> fixturePragma [
	"A pragma whose selector and arguments are selectors"

	<vmpoFixturePragma: #vmpoFixturePragmaArgument with: #(#@ #vmpoFixturePragmaNested)>
	^ self
]

{ #category : 'fixtures' }
VMPrimitiveOverridesSpecialSelectorTest >> fixtureScoped [
	"The selector that testScopedSelector scopes in my package"

	^ #vmpoFixtureScoped
]

{ #category : 'fixtures' }
VMPrimitiveOverridesSpecialSelectorTest >> fixtureSends [
	"Sends of special selectors outside blocks"

	^ (3 @ 4) x == (self at: 1) size
]

{ #category : 'helpers' }
VMPrimitiveOverridesSpecialSelectorTest >> pharo: aBlock [
	"The value of aBlock with Pharo's code"

	| hidden |
	hidden := VMPrimitiveOverrides hidden.
	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: hidden ]
]

{ #category : 'data' }
VMPrimitiveOverridesSpecialSelectorTest >> randomSymbols: count [
	"count symbols of the image, drawn with a fixed seed from those sorted"

	| symbols random |
	symbols := (Symbol allSymbols asArray select: [ :each | each isSymbol ]) sort: [ :a :b | a <= b ].
	random := Random seed: 42.
	^ (1 to: count) collect: [ :i | symbols at: (random nextInteger: symbols size) ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSpecialSelectorTest >> same: anAnswer as: anotherAnswer [
	"The same kind of answer; for values, the same class and the same elements, identical, in the same order"

	| a b |
	anAnswer first = anotherAnswer first ifFalse: [ ^ false ].
	anAnswer first = #error ifTrue: [ ^ anAnswer = anotherAnswer ].
	a := anAnswer second.
	b := anotherAnswer second.
	a class == b class ifFalse: [ ^ false ].
	a size = b size ifFalse: [ ^ false ].
	a asArray with: b asArray do: [ :x :y | x == y ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'data' }
VMPrimitiveOverridesSpecialSelectorTest >> specialSelectors [
	"The 32 special selectors"

	^ (1 to: Smalltalk specialSelectorSize) collect: [ :index | Smalltalk specialSelectorAt: index ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSpecialSelectorTest >> testFixturesFound [
	"The searches find my fixtures, both ways"

	| navigation |
	navigation := SystemNavigation default.
	{
		#vmpoFixtureInCleanBlock: -> #fixtureCleanBlock.
		#+ -> #fixtureCleanBlock.
		#vmpoFixtureInBlock -> #fixtureFullBlock.
		#value: -> #fixtureFullBlock.
		#vmpoFixtureInArray -> #fixtureLiterals.
		#vmpoFixtureNested -> #fixtureLiterals.
		#x -> #fixtureLiterals.
		#vmpoFixturePragma:with: -> #fixturePragma.
		#vmpoFixturePragmaArgument -> #fixturePragma.
		#vmpoFixturePragmaNested -> #fixturePragma.
		#@ -> #fixtureSends.
		#== -> #fixtureSends.
		#size -> #fixtureSends } do: [ :each |
		{ false. true } do: [ :hidden |
			| found |
			found := hidden
				         ifTrue: [ self pharo: [ self class thoroughWhichMethodsReferTo: each key ] ]
				         ifFalse: [ self class thoroughWhichMethodsReferTo: each key ].
			self
				assert: (found includes: self class >> each value)
				description: [ each printString , ' hidden: ' , hidden printString ] ] ].
	self assert: ((navigation allReferencesTo: 'vmpoFixtureString') includes: self class >> #fixtureLiterals).
	self assert: ((navigation allReferencesTo: 424242) includes: self class >> #fixtureLiterals).
	self assert: ((navigation allSendersOf: #vmpoFixtureInCleanBlock:) includes: self class >> #fixtureCleanBlock)
]

{ #category : 'tests' }
VMPrimitiveOverridesSpecialSelectorTest >> testHasSelector [
	"CompiledCode>>#hasSelector: of the methods of a few classes, for the special selectors and selectors of the image"

	| selectors |
	selectors := self specialSelectors , #( #ifTrue: #and: #whileTrue: #printOn: #vmpoFixtureInArray #vmpoFixturePragma:with: #vmpoFixtureInCleanBlock: ) , (self randomSymbols: 50).
	self classesOfTheSearches do: [ :class |
		class methods do: [ :method |
			| answers pharo |
			answers := selectors collect: [ :selector | self answerOf: [ method hasSelector: selector ] ].
			pharo := self pharo: [ selectors collect: [ :selector | self answerOf: [ method hasSelector: selector ] ] ].
			self assert: answers equals: pharo ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSpecialSelectorTest >> testLookupChecksKept [
	"These overrides name none of the methods of the checks of the lookups: loaded with them, the checks hold"

	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'no UtilsPlugin of version 1.4' ].
	VMPrimitiveOverrides hidden ifTrue: [ ^ self skip: 'hidden' ].
	self assert: VMPrimitiveOverrides lookupChecks notNil.
	self assert: VMPrimitiveOverrides implementorsChecks notNil
]

{ #category : 'tests' }
VMPrimitiveOverridesSpecialSelectorTest >> testReferencesToLiterals [
	"The methods of the image that refer to literals that are no selectors"

	self timeLimit: 600 seconds.
	{
		Smalltalk globals bindingOf: #OrderedCollection.
		Smalltalk globals bindingOf: #Transcript.
		Smalltalk globals bindingOf: self class name.
		VMPrimitiveOverrides bindingOf: #Hidden.
		424242.
		'vmpoFixtureString'.
		nil.
		Object } do: [ :literal | self assertReferencesTo: literal ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSpecialSelectorTest >> testReferencesToSelectors [
	"The methods of the image that refer to special selectors, inlined ones, and selectors in blocks, clean blocks, literal Arrays and pragmas"

	self timeLimit: 900 seconds.
	#( #== #value: #+ #x #at:put: #class #ifTrue: #whileTrue: #printOn: #add: #ifEmpty: #vmpoFixtureInCleanBlock: #vmpoFixtureInArray #vmpoFixtureNested #vmpoFixturePragma:with: #vmpoFixturePragmaArgument #vmpoFixtureNoSuchSelector ) , (self randomSymbols: 3)
		do: [ :selector | self assertReferencesTo: selector ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSpecialSelectorTest >> testScopedSelector [
	"In Pharo 15 and later: when the package of my class scopes #vmpoFixtureScoped, Pharo's code looks in my methods for that ScopedSelector, which none has, and not for the Symbol of fixtureScoped; the override finds the same methods"

	| package kept scoped navigation |
	(Smalltalk globals includesKey: #ScopedSelector) ifFalse: [ ^ self skip: 'no ScopedSelector' ].
	(SystemNavigation >> #allReferencesTo:) sourceCode
		ifNotNil: [ :source | (source includesSubstring: 'visibleSelectorForSymbol:') ifFalse: [ ^ self skip: 'allReferencesTo: without scoped selectors' ] ].
	navigation := SystemNavigation default.
	package := self class package.
	kept := package instVarNamed: #scopedSelectors.
	scoped := (Smalltalk globals at: #ScopedSelector) new.
	scoped symbol: #vmpoFixtureScoped.
	scoped owner: package.
	[
	package scopedSelectors at: #vmpoFixtureScoped put: scoped.
	self assert: (package visibleSelectorForSymbol: #vmpoFixtureScoped) identicalTo: scoped.
	self deny: ((self pharo: [ navigation allReferencesTo: #vmpoFixtureScoped ]) includes: self class >> #fixtureScoped).
	self assertReferencesTo: #vmpoFixtureScoped.
	self assertReferencesTo: scoped ] ensure: [
		package scopedSelectors removeKey: #vmpoFixtureScoped ifAbsent: [ nil ].
		package instVarNamed: #scopedSelectors put: kept ].
	self assert: ((navigation allReferencesTo: #vmpoFixtureScoped) includes: self class >> #fixtureScoped)
]

{ #category : 'tests' }
VMPrimitiveOverridesSpecialSelectorTest >> testSpecialSelectorIndexOrNil [
	"The index of every special selector and of every slot of their Array, of objects that are no special selectors, of the selectors of many classes and of random symbols of the image"

	| candidates |
	candidates := OrderedCollection new.
	candidates
		addAll: self specialSelectors;
		addAll: (Smalltalk specialObjectsArray at: 24);
		addAll: { nil. true. false. 0. 1. 2. 3. 24. 3.0. $+. #+ asString. '=='. 'size' asWideString. #( #+ ). Array. Smalltalk specialObjectsArray at: 24. Smalltalk specialObjectsArray. Object new };
		addAll: #( #ifTrue: #ifTrue:ifFalse: #and: #or: #whileTrue: #to:do: #yourself #value:value: #new:withAll: #atEnd: #x: #y: #'+-' );
		addAll: (self randomSymbols: 3000).
	{ Object. OrderedCollection. SmallInteger. String. Behavior. Point. ReadStream } do: [ :class |
		candidates addAll: class selectors; addAll: class class selectors ].
	candidates do: [ :each |
		self
			assert: (self answerOf: [ Smalltalk specialSelectorIndexOrNil: each ])
			equals: (self pharo: [ self answerOf: [ Smalltalk specialSelectorIndexOrNil: each ] ]) ].
	self specialSelectors doWithIndex: [ :selector :index |
		self assert: (Smalltalk specialSelectorIndexOrNil: selector) equals: index ].
	self assert: (Smalltalk specialSelectorIndexOrNil: #ifTrue:) isNil.
	self assert: (Smalltalk specialSelectorIndexOrNil: 1) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesSpecialSelectorTest >> testThoroughWhichMethodsReferTo [
	"The methods of a few classes that refer to special selectors, other selectors and literals, in the same order"

	| literals |
	literals := self specialSelectors , #( #ifTrue: #and: #whileTrue: #printOn: #add: #vmpoFixtureInArray #vmpoFixtureNested #vmpoFixturePragmaArgument #vmpoFixtureInCleanBlock: 424242 nil ) , (self randomSymbols: 100).
	self classesOfTheSearches do: [ :class |
		literals do: [ :literal |
			self
				assert: (self same: (self answerOf: [ class thoroughWhichMethodsReferTo: literal ]) as: (self pharo: [ self answerOf: [ class thoroughWhichMethodsReferTo: literal ] ]))
				description: [ class printString , ' ' , literal printString ] ] ]
]
