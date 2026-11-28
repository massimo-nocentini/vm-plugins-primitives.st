"
I check the overrides of `Behavior>>#canUnderstand:` (behind `respondsTo:`) and `SystemNavigation>>#allImplementorsOf:`: each answers what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`, on the behaviors and selectors of the image and on method dictionaries made to meet each rule of the primitives (a nil methodDict, another class of dictionary, a key out of its place, a nil value, a full table, a forwarder, selectors without a hash, a class that overrides `includesSelector:`). Without a UtilsPlugin of version 1.4 the overrides always run Pharo's code, and the tests of the primitives skip.
"
Class {
	#name : 'VMPrimitiveOverridesLookupTest',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> anonymousClassWith: aMethodDictionaryOrNil [
	"A new subclass of Object, in no environment, whose methodDict slot holds aMethodDictionaryOrNil (only the class is sent messages: its metaclass has a dictionary of its own)"

	| class |
	class := Object newAnonymousSubclass.
	class instVarAt: 2 put: aMethodDictionaryOrNil.
	^ class
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> answerOf: aBlock [
	"The value of aBlock, or the class of the error it signals"

	^ [ aBlock value ]
		  on: Error
		  do: [ :error | error class ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> assertCanUnderstand: aBehavior selector: aSelector [
	"aBehavior canUnderstand: aSelector answers as Pharo's code answers"

	self
		assert: (self answerOf: [ aBehavior canUnderstand: aSelector ]) = (self pharo: [ self answerOf: [ aBehavior canUnderstand: aSelector ] ])
		description: [ aBehavior printString , ' canUnderstand: ' , aSelector printString ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> dictionaryWithKeys: keys values: values size: size [
	"A MethodDictionary of size slots holding keys and values at the indexes given, as they are, out of their places too (keys and values are Arrays of index -> object)"

	| dictionary array |
	dictionary := MethodDictionary basicNew: size.
	array := Array new: size.
	keys do: [ :each | dictionary basicAt: each key put: each value ].
	values do: [ :each | array at: each key put: each value ].
	dictionary instVarAt: 1 put: keys size.
	dictionary instVarAt: 2 put: array.
	^ dictionary
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> homeOf: aSelector size: size [
	"The index where MethodDictionary>>#scanFor: starts to look for aSelector in a dictionary of size slots"

	^ aSelector basicIdentityHash \\ size + 1
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> pharo: aBlock [
	"The value of aBlock with Pharo's code"

	| hidden |
	hidden := VMPrimitiveOverrides hidden.
	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: hidden ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> primCanUnderstand: aSelector in: aBehavior [

	^ VMPrimitiveOverrides primCanUnderstand: aSelector in: aBehavior dictionaryClass: MethodDictionary
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> sameElements: aCollection as: anotherCollection [
	"The same class, and the same elements, identical, in the same order"

	aCollection class == anotherCollection class ifFalse: [ ^ false ].
	aCollection size = anotherCollection size ifFalse: [ ^ false ].
	aCollection asArray with: anotherCollection asArray do: [ :a :b | a == b ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'data' }
VMPrimitiveOverridesLookupTest >> selectorsOfTheImage [
	"Selectors of many classes of the image, and some that no class has"

	| selectors |
	selectors := OrderedCollection new.
	{ Object. ProtoObject. OrderedCollection. String. Behavior. Class. Metaclass. Integer. SmallInteger. Morph. TestCase. Date. Duration }
		do: [ :class |
			selectors addAll: (class selectors asSortedCollection asArray first: (class selectors size min: 40)).
			selectors addAll: (class class selectors asSortedCollection asArray first: (class class selectors size min: 10)) ].
	selectors addAll: #( #lkNoSuchSelector #lkNoSuchSelector: #new #initialize #printOn: #= #hash #ifEmpty: #asDateAndTime #foo #doesNotUnderstand: #yourself ).
	^ selectors asSet asSortedCollection asArray
]

{ #category : 'running' }
VMPrimitiveOverridesLookupTest >> setUp [

	super setUp.
	random := Random seed: 42
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testAllImplementorsOf [
	"The image's implementors of many selectors, the methods in the same order"

	| navigation answer |
	navigation := SystemNavigation default.
	VMPrimitiveOverrides hasLookup ifTrue: [
		self assert: (VMPrimitiveOverrides implementorsOf: #printOn: in: navigation allBehaviors) notNil ].
	((self selectorsOfTheImage select: [ :each | each hash \\ 4 = 0 ]) , #( #printOn: #initialize #= #ifEmpty: #lkNoSuchSelector ) , { 'printOn:'. 3. nil })
		do: [ :selector |
			answer := self answerOf: [ navigation allImplementorsOf: selector ].
			self
				assert: (self sameElements: answer as: (self pharo: [ self answerOf: [ navigation allImplementorsOf: selector ] ]))
				description: [ 'allImplementorsOf: ' , selector printString ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testCanUnderstandDictionaries [
	"The rules of the probe: a nil methodDict, another class of dictionary, a key out of its place, a nil value, a full table, a forwarder"

	| class dictionary home other key |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	"a nil methodDict is an empty one (Behavior>>#methodDict): the superclasses answer (a Symbol in no dictionary may have no identity hash yet: the primitive then answers nil)"
	#lkNoSuchSelector basicIdentityHash.
	class := self anonymousClassWith: nil.
	self assert: (self primCanUnderstand: #printOn: in: class) equals: true.
	self assert: (self primCanUnderstand: #lkNoSuchSelector in: class) equals: false.
	#( #printOn: #lkNoSuchSelector ) do: [ :each | self assertCanUnderstand: class selector: each ].
	"another class of dictionary: Pharo's code reads it"
	class := self anonymousClassWith: (Dictionary new at: #lkFoo put: Object >> #yourself; yourself).
	self assert: (self primCanUnderstand: #lkFoo in: class) isNil.
	#( #lkFoo #printOn: ) do: [ :each | self assertCanUnderstand: class selector: each ].
	"a key after a nil, out of the place where scanFor: looks: not there"
	key := #lkMisplaced.
	home := self homeOf: key size: 32.
	dictionary := self
		              dictionaryWithKeys: { (home \\ 32 + 1 -> key) }
		              values: { (home \\ 32 + 1 -> (Object >> #yourself)) }
		              size: 32.
	class := self anonymousClassWith: dictionary.
	self assert: (self primCanUnderstand: key in: class) equals: false.
	self assertCanUnderstand: class selector: key.
	"the key in its place, its value nil: not there"
	dictionary := self dictionaryWithKeys: { (home -> key) } values: #(  ) size: 32.
	class := self anonymousClassWith: dictionary.
	self assert: (self primCanUnderstand: key in: class) equals: false.
	self assertCanUnderstand: class selector: key.
	"the key in its place and a value: there"
	dictionary := self dictionaryWithKeys: { (home -> key) } values: { (home -> (Object >> #yourself)) } size: 32.
	class := self anonymousClassWith: dictionary.
	self assert: (self primCanUnderstand: key in: class) equals: true.
	self assertCanUnderstand: class selector: key.
	"a full table without the selector: Pharo's code fails, and so does the override"
	other := (1 to: 8) collect: [ :each | Object new ].
	dictionary := self
		              dictionaryWithKeys: ((1 to: 8) collect: [ :each | each -> (other at: each) ])
		              values: ((1 to: 8) collect: [ :each | each -> (Object >> #yourself) ])
		              size: 8.
	class := self anonymousClassWith: dictionary.
	self assert: (self primCanUnderstand: key in: class) isNil.
	self assertCanUnderstand: class selector: key.
	self assert: (self answerOf: [ class canUnderstand: key ]) equals: Error.
	"a forwarder as a key: the VM's become: leaves it until the slot is read again"
	key := Object new.
	home := self homeOf: key size: 32.
	dictionary := self dictionaryWithKeys: { (home -> key) } values: { (home -> (Object >> #yourself)) } size: 32.
	class := self anonymousClassWith: dictionary.
	other := Object new.
	key becomeForward: other.
	self assert: ((self primCanUnderstand: other in: class) ifNil: [ true ]).
	self assertCanUnderstand: class selector: other.
	self assert: (class canUnderstand: other)
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testCanUnderstandOfTheImage [
	"Every 23rd behavior of the image, its metaclass, and Traits, with the selectors of many classes"

	| behaviors selectors byPrimitive |
	behaviors := OrderedCollection new.
	SystemNavigation default allBehaviors doWithIndex: [ :each :index | index \\ 23 = 0 ifTrue: [ behaviors add: each ] ].
	behaviors addAll: { ProtoObject. ProtoObject class. Object. Metaclass. Metaclass class. Class. Behavior. MethodDictionary. SmallInteger }.
	behaviors addAll: ((Smalltalk globals allClasses select: [ :each | each hasTraitComposition ]) first: 20).
	selectors := self selectorsOfTheImage.
	byPrimitive := 0.
	behaviors do: [ :behavior |
		((selectors select: [ :each | random next < 0.25 ]) , (behavior selectors asArray first: (behavior selectors size min: 5)))
			do: [ :selector |
				(self primCanUnderstand: selector in: behavior) ifNotNil: [ byPrimitive := byPrimitive + 1 ].
				self assertCanUnderstand: behavior selector: selector ] ].
	VMPrimitiveOverrides hasLookup ifTrue: [ self assert: byPrimitive > 10000 ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testCanUnderstandOverridden [
	"A class whose class side overrides canUnderstand: keeps its method, also behind respondsTo:"

	| class |
	class := Object newAnonymousSubclass.
	class class compile: 'canUnderstand: aSelector ^ aSelector == #lkYes'.
	self assert: (class canUnderstand: #lkYes).
	self deny: (class canUnderstand: #printOn:).
	self assert: (class new respondsTo: #lkYes).
	self deny: (class new respondsTo: #printOn:)
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testCanUnderstandSelectors [
	"Selectors that are not hashed Symbols: immediates, nil, Strings, a new object without an identity hash yet"

	| fresh |
	VMPrimitiveOverrides hasLookup ifTrue: [
		self assert: (self primCanUnderstand: 3 in: Object) isNil.
		self assert: (self primCanUnderstand: $a in: Object) isNil.
		self assert: (self primCanUnderstand: 1.5 in: Object) isNil.
		self assert: (self primCanUnderstand: Object new in: Object) isNil ].
	{ 3. $a. 1.5. nil. 'printOn:'. #printOn:. Object new. true. 1 / 2. SmallInteger maxVal + 1 } do: [ :each |
		self assertCanUnderstand: Object selector: each.
		self assertCanUnderstand: OrderedCollection class selector: each ].
	fresh := Object new.
	self deny: (OrderedCollection canUnderstand: fresh).
	self deny: (self pharo: [ OrderedCollection canUnderstand: fresh ])
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testImplementorsOfRules [
	"implementorsOf:in: answers nil, and Pharo's code runs, for an element that is not a behavior, for a class that overrides includesSelector: on its class side, and for a collection that is not an OrderedCollection"

	| class behaviors pharos |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	class := Object newAnonymousSubclass.
	class compile: 'lkFoo ^ 1'.
	pharos := [ :collection | collection select: [ :each | each includesSelector: #lkFoo ] thenCollect: [ :each | each >> #lkFoo ] ].
	behaviors := OrderedCollection withAll: { OrderedCollection. class. class class. Object }.
	self assert: (self sameElements: (VMPrimitiveOverrides implementorsOf: #lkFoo in: behaviors) as: (pharos value: behaviors)).
	self assert: (VMPrimitiveOverrides implementorsOf: #lkFoo in: behaviors) first equals: class >> #lkFoo.
	self assert: (VMPrimitiveOverrides implementorsOf: #lkFoo in: behaviors asArray) isNil.
	self assert: (VMPrimitiveOverrides implementorsOf: #lkFoo in: (OrderedCollection withAll: { Object. Protocol named: #lkFoo })) isNil.
	self assert: (VMPrimitiveOverrides implementorsOf: #lkFoo in: (OrderedCollection withAll: { Object. nil })) isNil.
	self assert: (VMPrimitiveOverrides implementorsOf: #lkFoo in: (OrderedCollection withAll: { Object. 3 })) isNil.
	self assert: (VMPrimitiveOverrides implementorsOf: 3 in: behaviors) isNil.
	self assert: (VMPrimitiveOverrides implementorsOf: #lkFoo in: OrderedCollection new) equals: OrderedCollection new.
	class class compile: 'includesSelector: aSelector ^ false'.
	self assert: (VMPrimitiveOverrides implementorsOf: #lkFoo in: behaviors) isNil.
	self assert: (pharos value: behaviors) isEmpty.
	class class removeSelector: #includesSelector:.
	self assert: (self sameElements: (VMPrimitiveOverrides implementorsOf: #lkFoo in: behaviors) as: (pharos value: behaviors)).
	"a metaclass whose methodDict is nil: the VM would send cannotInterpret:"
	behaviors := OrderedCollection withAll: { Object. Object newAnonymousSubclass }.
	behaviors last class instVarAt: 2 put: nil.
	self assert: (VMPrimitiveOverrides implementorsOf: #lkFoo in: behaviors) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testOverridesArePresent [

	#( #( Behavior canUnderstand: ) #( SystemNavigation allImplementorsOf: ) ) do: [ :each |
		self
			assert: ((Smalltalk globals at: each first) >> each second) package name
			equals: 'VM-Plugins-Primitives-Overrides' ].
	"the methods that Pharo's canUnderstand: sends, and that the primitive reads as slots or follows, are Pharo's: no other behavior implements them (primitive_implementors checks the lookup of #includesSelector:, which Extension overrides in Pharo 15)"
	#( #methodDict #superclass #compiledMethodAt:ifPresent: #withAllSuperclassesDo: #classAndMethodFor:do:ifAbsent: )
		do: [ :selector |
			self
				assert: (Behavior withAllSubclasses select: [ :each | each includesSelector: selector ]) asArray
				equals: { Behavior } ].
	self assert: MethodDictionary subclasses isEmpty.
	self assert: (MethodDictionary lookupSelector: #includesKey:) methodClass equals: Dictionary.
	self assert: (MethodDictionary lookupSelector: #at:ifPresent:) methodClass equals: MethodDictionary.
	self assert: (MethodDictionary lookupSelector: #scanFor:) methodClass equals: MethodDictionary.
	self assert: (MethodDictionary lookupSelector: #findElementOrNil:) methodClass equals: HashedCollection.
	self assert: SystemNavigation default allBehaviors class equals: OrderedCollection.
	self assert: (OrderedCollection lookupSelector: #select:thenCollect:) methodClass equals: OrderedCollection
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testPrimitiveErrorCodes [
	"The failures of primitive_canunderstand and primitive_implementors: the argument count and the kinds of the arguments (pharo-vm, docs/UtilsPlugin.md, Primitive contract)"

	| can can2 implementors codeOf |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	can := Object compiler compile: 'code: s in: b class: c <primitive: ''primitive_canunderstand'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	can2 := Object compiler compile: 'code: s in: b <primitive: ''primitive_canunderstand'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	implementors := Object compiler compile:
		                'code: s in: b checking: m named: n class: c <primitive: ''primitive_implementors'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	codeOf := [ :method :arguments | method valueWithReceiver: nil arguments: arguments ].
	#lkFoo basicIdentityHash.
	self assert: (codeOf value: can value: { #printOn:. Object. MethodDictionary }) equals: true.
	self assert: (codeOf value: can value: { #printOn:. 3. MethodDictionary }) isNil.
	self assert: (codeOf value: can value: { #printOn:. Object. 3 }) equals: #( #failed #'bad argument' ).
	self assert: (codeOf value: can2 value: { #printOn:. Object }) equals: #( #failed #'bad number of arguments' ).
	self
		assert: (codeOf value: implementors value: { #lkFoo. { Object }. Behavior >> #includesSelector:. #includesSelector:. MethodDictionary })
		equals: #(  ).
	{ { #lkFoo. OrderedCollection with: Object. Behavior >> #includesSelector:. #includesSelector:. MethodDictionary }.
	  { #lkFoo. { Object }. 3. #includesSelector:. MethodDictionary }.
	  { #lkFoo. { Object }. Behavior >> #includesSelector:. #includesSelector:. 3 } } do: [ :each |
		self assert: (codeOf value: implementors value: each) equals: #( #failed #'bad argument' ) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testRespondsTo [
	"respondsTo: of objects of many classes"

	{ 3. nil. true. $a. 1.5. 'abc'. #abc. Object new. OrderedCollection new. Date today. Duration zero. 1 / 2. Object. Object class. [ 1 ]. thisContext }
		do: [ :object |
			#( #printOn: #asDateAndTime #lkNoSuchSelector #value #new #+ #isNil #days ) do: [ :selector |
				self
					assert: (object respondsTo: selector) = (self pharo: [ object respondsTo: selector ])
					description: [ object printString , ' respondsTo: ' , selector printString ] ] ]
]
