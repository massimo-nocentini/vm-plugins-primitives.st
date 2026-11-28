"
I check the overrides of `Behavior>>#canUnderstand:` (behind `respondsTo:`) and `SystemNavigation>>#allImplementorsOf:`: each answers what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`, on the behaviors and selectors of the image and on method dictionaries made to meet each rule of the primitives (a nil methodDict, another class of dictionary, a key out of its place, a nil value, a full table, a forwarder, selectors without a hash), on classes whose class side overrides a message that Pharo's code sends (`methodDict`, `superclass`, `compiledMethodAt:ifPresent:`, `withAllSuperclassesDo:`, `classAndMethodFor:do:ifAbsent:`, `includesSelector:`), on superclasses that are not behaviors, on long chains of superclasses and on many classes, and on checks that name other methods, on selectors whose class overrides `basicIdentityHash`, on the order of the messages that `allImplementorsOf:` sends to the elements, on methods of `Behavior` changed after the load (the checks are then dropped), and on small environments. Without a UtilsPlugin of version 1.4 the overrides always run Pharo's code, and the tests of the primitives skip.
"
Class {
	#name : 'VMPrimitiveOverridesLookupTest',
	#superclass : 'TestCase',
	#instVars : [
		'random',
		'keptChecks',
		'keptImplementorsChecks'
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
VMPrimitiveOverridesLookupTest >> checks [
	"The checks of canUnderstand: for the methods of the image as they are when the test starts, one Array for the whole test (the plugin keeps its lookups for one checks Array)"

	^ keptChecks ifNil: [ keptChecks := VMPrimitiveOverrides currentLookupMethods first ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> classWithClassSide: aSource [
	"A new subclass of Object, in no environment, whose class side has the method aSource, and which has the method lkFoo"

	^ (self classesWithClassSide: aSource) first
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> classesWithClassSide: aSource [
	"A new subclass of Object, in no environment, whose class side has the method aSource, and which has the method lkFoo, and a subclass of it (the methods are put into the method dictionaries as they are, without announcing them: the tools that listen would send the class the overridden messages, so would the class builder)"

	| class subclass method |
	class := Object newAnonymousSubclass.
	subclass := class newAnonymousSubclass.
	method := class compiler compile: 'lkFoo ^ 1'.
	class methodDict at: method selector put: method.
	method := class class compiler compile: aSource.
	class class methodDict at: method selector put: method.
	method selector flushCache.
	^ { class. subclass }
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> implementorsChecks [
	"The checks of allImplementorsOf: for the methods of the image as they are when the test starts, one Array for the whole test"

	^ keptImplementorsChecks ifNil: [ keptImplementorsChecks := VMPrimitiveOverrides currentLookupMethods last ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> pharoImplementorsOf: aSelector in: behaviors [
	"What Pharo's SystemNavigation>>#allImplementorsOf: answers for these behaviors, or the class of the error it signals"

	^ self answerOf: [ behaviors select: [ :each | each includesSelector: aSelector ] thenCollect: [ :each | each >> aSelector ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> assertImplementorsOf: aSelector in: behaviors [
	"The loop of the primitive (OrderedCollection>>#implementorsOf:checks:, for an OrderedCollection, whatever its size) and VMPrimitiveOverrides class>>#implementorsOf:in:checks: answer what Pharo's code answers, with the same methods in the same order, or the same class of error"

	| pharo |
	pharo := self pharoImplementorsOf: aSelector in: behaviors.
	behaviors class == OrderedCollection ifTrue: [
		self
			assert: (self same: (self answerOf: [ behaviors implementorsOf: aSelector checks: self implementorsChecks ]) as: pharo)
			description: [ 'implementorsOf: ' , aSelector printString , ' checks: in ' , behaviors printString ] ].
	self
		assert: (self same: (self answerOf: [ VMPrimitiveOverrides implementorsOf: aSelector in: behaviors checks: self implementorsChecks ]) as: pharo)
		description: [ 'implementorsOf: ' , aSelector printString , ' in: ' , behaviors printString ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> same: anAnswer as: anotherAnswer [
	"The same collection (sameElements:as:) or the same class of error"

	^ (anAnswer isKindOf: Collection)
		  ifTrue: [ (anotherAnswer isKindOf: Collection) and: [ self sameElements: anAnswer as: anotherAnswer ] ]
		  ifFalse: [ anAnswer == anotherAnswer ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> primCanUnderstand: aSelector in: aBehavior [

	^ VMPrimitiveOverrides primCanUnderstand: aSelector in: aBehavior checks: self checks
]

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> primImplementorsOf: aSelector in: behaviors [

	^ VMPrimitiveOverrides primImplementorsOf: aSelector in: behaviors from: 1 to: behaviors size checks: self implementorsChecks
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

{ #category : 'running' }
VMPrimitiveOverridesLookupTest >> tearDown [
	"A test may have made the primitives answer 0 (lookupFailed:): the checks are verified again"

	VMPrimitiveOverrides verifyLookup.
	super tearDown
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testAllImplementorsOf [
	"The image's implementors of many selectors, the methods in the same order"

	| navigation answer |
	navigation := SystemNavigation default.
	VMPrimitiveOverrides hasLookup ifTrue: [
		self assert: ((self primImplementorsOf: #printOn: in: navigation allBehaviors asArray) isKindOf: Array) ].
	((self selectorsOfTheImage select: [ :each | each hash \\ 4 = 0 ]) , #( #printOn: #initialize #= #ifEmpty: #lkNoSuchSelector ) , { 'printOn:'. 3. nil })
		do: [ :selector |
			answer := self answerOf: [ navigation allImplementorsOf: selector ].
			self
				assert: (self sameElements: answer as: (self pharo: [ self answerOf: [ navigation allImplementorsOf: selector ] ]))
				description: [ 'allImplementorsOf: ' , selector printString ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testChangedPharoMethods [
	"A method of Behavior or MethodDictionary that the checks name, replaced after the package was loaded (here by a copy, which runs the same code, put into the dictionary without an announcement): the primitives answer 0, the overrides answer as Pharo's code does and drop the checks (lookupFailed:), so that the next calls run Pharo's code at once; verifyLookup takes them again once the method is back"

	| behaviors canChecks implementorsChecks |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	behaviors := OrderedCollection withAll: { Object. OrderedCollection. Object class }.
	canChecks := VMPrimitiveOverrides lookupChecks.
	implementorsChecks := VMPrimitiveOverrides implementorsChecks.
	{ Behavior -> #superclass. Behavior -> #includesSelector:. Behavior -> #>>. MethodDictionary -> #scanFor:. MethodDictionary -> #at:ifAbsent: } do: [ :each |
		| method usedByCan usedByImplementors |
		method := each key >> each value.
		usedByCan := (canChecks third , canChecks fourth) includes: each value.
		usedByImplementors := (implementorsChecks third , implementorsChecks fourth) includes: each value.
		[
		each key methodDict at: each value put: method copy.
		usedByCan ifTrue: [
			self assert: (VMPrimitiveOverrides primCanUnderstand: #printOn: in: OrderedCollection checks: canChecks) equals: 0 ].
		usedByImplementors ifTrue: [
			self assert: (VMPrimitiveOverrides primImplementorsOf: #printOn: in: behaviors asArray from: 1 to: 3 checks: implementorsChecks) equals: 0 ].
		self assertCanUnderstand: OrderedCollection selector: #printOn:.
		self assert: VMPrimitiveOverrides lookupChecks isNil equals: usedByCan.
		self assert: (behaviors implementorsOf: #printOn: checks: implementorsChecks) asArray equals: (self pharoImplementorsOf: #printOn: in: behaviors) asArray.
		self assert: VMPrimitiveOverrides implementorsChecks isNil equals: usedByImplementors.
		self assertCanUnderstand: OrderedCollection selector: #printOn: ] ensure: [ each key methodDict at: each value put: method ].
		VMPrimitiveOverrides verifyLookup.
		self assert: VMPrimitiveOverrides lookupChecks identicalTo: canChecks.
		self assert: VMPrimitiveOverrides implementorsChecks identicalTo: implementorsChecks.
		self assert: (VMPrimitiveOverrides primCanUnderstand: #printOn: in: OrderedCollection checks: canChecks) equals: true ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testChangedPharoMethodsAnnounced [
	"A change of a method of one of the selectors of the checks is announced (SystemAnnouncer): the checks are verified then, and dropped when the method of MethodDictionary (or Behavior) is no longer the one they name, before any primitive is called; they come back with the method (verifyLookup), also when the image starts"

	| method class canChecks implementorsChecks |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	canChecks := VMPrimitiveOverrides lookupChecks.
	implementorsChecks := VMPrimitiveOverrides implementorsChecks.
	self assert: (VMPrimitiveOverrides lookupSelectors includesAll: #( #superclass #includesSelector: #scanFor: #basicIdentityHash #>> #basicAt: )).
	method := MethodDictionary >> #scanFor:.
	class := self classWithClassSide: 'scanFor: anObject ^ 0'.
	[
	MethodDictionary methodDict at: #scanFor: put: method copy.
	"an anonymous class announces the removal of a method; the primitives are not called on the way"
	class class removeSelector: #scanFor:.
	self assert: VMPrimitiveOverrides lookupChecks isNil.
	self assert: VMPrimitiveOverrides implementorsChecks isNil.
	self assertCanUnderstand: OrderedCollection selector: #printOn:.
	self assertImplementorsOf: #printOn: in: (OrderedCollection withAll: { Object. OrderedCollection. Object class }) ] ensure: [
		MethodDictionary methodDict at: #scanFor: put: method ].
	VMPrimitiveOverrides verifyLookup.
	self assert: VMPrimitiveOverrides lookupChecks identicalTo: canChecks.
	self assert: VMPrimitiveOverrides implementorsChecks identicalTo: implementorsChecks.
	"verifyLookup at the start of the image: the same"
	[
	MethodDictionary methodDict at: #scanFor: put: method copy.
	VMPrimitiveOverrides startUp: true.
	self assert: VMPrimitiveOverrides lookupChecks isNil.
	self assert: VMPrimitiveOverrides implementorsChecks isNil ] ensure: [ MethodDictionary methodDict at: #scanFor: put: method ].
	VMPrimitiveOverrides startUp: true.
	self assert: VMPrimitiveOverrides lookupChecks identicalTo: canChecks.
	self assert: VMPrimitiveOverrides implementorsChecks identicalTo: implementorsChecks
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
	"implementorsOf:in: asks the elements that are not behaviors, a class that overrides includesSelector: on its class side, and one whose metaclass has a nil methodDict; it stops at the first of them; a collection that is not an OrderedCollection runs Pharo's code"

	| class behaviors |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	class := Object newAnonymousSubclass.
	class compile: 'lkFoo ^ 1'.
	behaviors := OrderedCollection withAll: { OrderedCollection. class. class class. Object }.
	self assert: (self primImplementorsOf: #lkFoo in: behaviors asArray) equals: { class }.
	self assertImplementorsOf: #lkFoo in: behaviors.
	self assert: (behaviors implementorsOf: #lkFoo checks: self implementorsChecks) first equals: class >> #lkFoo.
	self assertImplementorsOf: #lkFoo in: behaviors asArray.
	"the primitive stops at the first element it does not read"
	self assert: (self primImplementorsOf: #lkFoo in: { Object. Protocol named: #lkFoo. nil. 3. class }) equals: #( 2 ).
	self
		assert: (VMPrimitiveOverrides primImplementorsOf: #lkFoo in: { Object. Protocol named: #lkFoo. nil. 3. class } from: 3 to: 5 checks: self implementorsChecks)
		equals: #( 3 ).
	self
		assert: (VMPrimitiveOverrides primImplementorsOf: #lkFoo in: { class. Object. 3. class } from: 1 to: 4 checks: self implementorsChecks)
		equals: { class. 3 }.
	self
		assert: (VMPrimitiveOverrides primImplementorsOf: #lkFoo in: { Object. Protocol named: #lkFoo. nil. 3. class } from: 5 to: 5 checks: self implementorsChecks)
		equals: { class }.
	{ { Object. Protocol named: #lkFoo }. { Object. nil }. { Object. 3 }. { class. Protocol named: #lkFoo. class class } } do: [ :each |
		self assertImplementorsOf: #lkFoo in: (OrderedCollection withAll: each) ].
	self assert: (self primImplementorsOf: 3 in: behaviors asArray) isNil.
	self assertImplementorsOf: 3 in: behaviors.
	self assert: (OrderedCollection new implementorsOf: #lkFoo checks: self implementorsChecks) equals: OrderedCollection new.
	class class compile: 'includesSelector: aSelector ^ false'.
	self assert: (self primImplementorsOf: #lkFoo in: behaviors asArray) equals: #( 2 ).
	self assert: (behaviors implementorsOf: #lkFoo checks: self implementorsChecks) isEmpty.
	self assertImplementorsOf: #lkFoo in: behaviors.
	class class compile: 'includesSelector: aSelector ^ true'.
	self assertImplementorsOf: #lkFoo in: behaviors.
	self assertImplementorsOf: #printOn: in: behaviors.
	class class removeSelector: #includesSelector:.
	self assert: (self primImplementorsOf: #lkFoo in: behaviors asArray) equals: { class }.
	self assertImplementorsOf: #lkFoo in: behaviors.
	"a metaclass whose methodDict is nil: the VM would send cannotInterpret:"
	behaviors := OrderedCollection withAll: { Object. Object newAnonymousSubclass }.
	behaviors last class instVarAt: 2 put: nil.
	self assert: (self primImplementorsOf: #lkFoo in: behaviors asArray) equals: #( 2 )
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testImplementorsOfManyClasses [
	"More classes on the lookups of includesSelector: than the elements: a chain of 200 subclasses (its metaclasses walked up to Behavior) and 100 classes, each with a superclass of its own, so that the set of checked classes grows many times"

	| deep classes wide |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	deep := Object.
	classes := OrderedCollection new.
	200 timesRepeat: [ classes add: (deep := deep newAnonymousSubclass) ].
	deep compile: 'lkFoo ^ 1'.
	(classes at: 120) compile: 'lkFoo ^ 2'.
	{ { deep }. { deep. deep class }. { classes first. deep. Object } } do: [ :each |
		self assert: (self primImplementorsOf: #lkFoo in: each) equals: { deep }.
		self assertImplementorsOf: #lkFoo in: (OrderedCollection withAll: each) ].
	self assertImplementorsOf: #lkFoo in: classes.
	self assert: (self primImplementorsOf: #lkFoo in: classes asArray) equals: { classes at: 120. deep }.
	wide := (1 to: 100) collect: [ :each | Object newAnonymousSubclass newAnonymousSubclass ].
	(wide at: 7) compile: 'lkFoo ^ 3'.
	self assert: (self primImplementorsOf: #lkFoo in: wide asArray , { deep }) equals: { wide at: 7. deep }.
	self assertImplementorsOf: #lkFoo in: (OrderedCollection withAll: wide , { deep. Object })
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testImplementorsOfNilMethod [
	"A metaclass whose dictionary has the key includesSelector: with a nil method: the VM would run nil, so the element is asked, as Pharo's code sends includesSelector: to it"

	| class behaviors dictionary index method |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	class := self classWithClassSide: 'includesSelector: aSelector ^ super includesSelector: aSelector'.
	dictionary := class class methodDict.
	index := dictionary scanFor: #includesSelector:.
	method := dictionary array at: index.
	behaviors := OrderedCollection withAll: { Object. class }.
	[
	dictionary array at: index put: nil.
	self assert: (self primImplementorsOf: #lkFoo in: behaviors asArray) equals: #( 2 ).
	self assertImplementorsOf: #lkFoo in: behaviors ] ensure: [ dictionary array at: index put: method ].
	self assertImplementorsOf: #lkFoo in: behaviors
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testClassSideOverrides [
	"A class side that overrides a message that Pharo's canUnderstand: or allImplementorsOf: sends: the primitives do not read that class, and the overrides answer what Pharo's code answers, for the class, a subclass, their instances (respondsTo:) and the implementors"

	| sources |
	sources := #( '>> aSelector ^ nil' 'compiledMethodAt: aSelector ^ nil' 'compiledMethodAt: aSelector ifPresent: aBlock ^ nil' 'withAllSuperclassesDo: aBlock aBlock value: self' 'methodDict ^ MethodDictionary new'
	              'superclass ^ nil' 'classAndMethodFor: aSelector do: aBlock ifAbsent: absentBlock ^ absentBlock value'
	              'includesSelector: aSelector ^ false' 'compiledMethodAt: aSelector ifPresent: aBlock ^ super compiledMethodAt: aSelector ifPresent: aBlock' ).
	sources do: [ :source |
		| classes class subclass |
		classes := self classesWithClassSide: source.
		class := classes first.
		subclass := classes last.
		(VMPrimitiveOverrides hasLookup and: [ #( 'includesSelector:' '>>' 'compiledMethodAt: aSelector ^' ) noneSatisfy: [ :each | source beginsWith: each ] ]) ifTrue: [
			self assert: (self primCanUnderstand: #lkFoo in: class) isNil description: source.
			self assert: (self primCanUnderstand: #printString in: subclass) isNil description: source.
			self assert: (self primCanUnderstand: #printString in: class class) notNil description: source ].
		(VMPrimitiveOverrides hasLookup and: [ #( 'includesSelector:' 'methodDict' '>>' 'compiledMethodAt: aSelector ^' ) anySatisfy: [ :each | source beginsWith: each ] ]) ifTrue: [
			self assert: (self primImplementorsOf: #lkFoo in: { Object. class. subclass. class class }) equals: #( 2 ).
			self
				assert: (VMPrimitiveOverrides primImplementorsOf: #lkFoo in: { Object. class. subclass. class class } from: 3 to: 4 checks: self implementorsChecks)
				equals: #( 3 ) ].
		{ class. subclass. class class } do: [ :each |
			#( #lkFoo #printString #lkNoSuchSelector ) do: [ :selector | self assertCanUnderstand: each selector: selector ] ].
		{ class new. subclass new. class } do: [ :each |
			#( #lkFoo #printString #lkNoSuchSelector #new ) do: [ :selector |
				self
					assert: (self answerOf: [ each respondsTo: selector ]) = (self pharo: [ self answerOf: [ each respondsTo: selector ] ])
					description: [ source , ' respondsTo: ' , selector ] ] ].
		#( #lkFoo #printString #lkNoSuchSelector ) do: [ :selector |
			self assertImplementorsOf: selector in: (OrderedCollection withAll: { Object. class. subclass. class class. OrderedCollection }) ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testCanUnderstandOtherSuperclasses [
	"A superclass slot that holds an object that is not a behavior, of 3 slots or of 2: Pharo's code sends it messages it does not understand, and so does the override"

	| behavior |
	behavior := Behavior new.
	{ Array with: nil with: nil with: nil. Array with: nil with: Object methodDict with: nil. 3 @ 4. Object new } do: [ :superclass |
		behavior instVarAt: 1 put: superclass.
		VMPrimitiveOverrides hasLookup ifTrue: [
			self assert: (self primCanUnderstand: #lkNoSuchSelector in: behavior) isNil.
			self assert: (self primCanUnderstand: #printString in: behavior) isNil ].
		#( #lkNoSuchSelector #printString ) do: [ :selector | self assertCanUnderstand: behavior selector: selector ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testChecksOfOtherMethods [
	"Checks that name another method for a message sent to the behaviors, to the dictionaries, or to the selector, as after a change of Pharo's method: the primitives do not stand for that code. Behavior's methods and MethodDictionary's are reached from every behavior, so the primitives answer 0 (no behavior); basicIdentityHash, from the class of the selector, nil"

	| other checks |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	other := Object >> #yourself.
	self assert: (self primCanUnderstand: #printString in: OrderedCollection) equals: true.
	1 to: 5 do: [ :index |
		checks := self checks copy.
		checks at: 3 put: (checks third copy at: index * 2 put: other; yourself).
		self assert: (VMPrimitiveOverrides primCanUnderstand: #printString in: OrderedCollection checks: checks) equals: 0.
		self assert: (VMPrimitiveOverrides primCanUnderstand: #printString in: ProtoObject checks: checks) equals: 0 ].
	1 to: 4 do: [ :index |
		checks := self checks copy.
		checks at: 4 put: (checks fourth copy at: index * 2 put: other; yourself).
		self assert: (VMPrimitiveOverrides primCanUnderstand: #printString in: OrderedCollection checks: checks) equals: 0 ].
	checks := self checks copy.
	checks at: 5 put: { #basicIdentityHash. other }.
	self assert: (VMPrimitiveOverrides primCanUnderstand: #printString in: OrderedCollection checks: checks) isNil.
	1 to: 4 do: [ :index |
		checks := self implementorsChecks copy.
		checks at: 3 put: (checks third copy at: index * 2 put: other; yourself).
		self assert: (VMPrimitiveOverrides primImplementorsOf: #printOn: in: { Object. Object class } from: 1 to: 2 checks: checks) equals: 0 ].
	1 to: 6 do: [ :index |
		checks := self implementorsChecks copy.
		checks at: 4 put: (checks fourth copy at: index * 2 put: other; yourself).
		self assert: (VMPrimitiveOverrides primImplementorsOf: #printOn: in: { Object. Object class } from: 1 to: 2 checks: checks) equals: 0 ].
	checks := self implementorsChecks copy.
	checks at: 5 put: { #basicIdentityHash. other }.
	self assert: (VMPrimitiveOverrides primImplementorsOf: #printOn: in: { Object. Object class } from: 1 to: 2 checks: checks) isNil.
	"another anchor: the same failures, at a class that not every lookup reaches, answer nil"
	checks := self checks copy.
	checks at: 2 put: nil; at: 3 put: (checks third copy at: 2 put: other; yourself).
	self assert: (VMPrimitiveOverrides primCanUnderstand: #printString in: OrderedCollection checks: checks) isNil.
	checks := self implementorsChecks copy.
	checks at: 2 put: nil; at: 3 put: (checks third copy at: 2 put: other; yourself).
	self assert: (VMPrimitiveOverrides primImplementorsOf: #printOn: in: { Object. Object class } from: 1 to: 2 checks: checks) equals: #( 1 ).
	"a selector of the checks that no dictionary has: the lookup goes past Behavior (a Symbol in no dictionary may have no hash yet: the primitive would answer nil)"
	#lkNoSuchSelector basicIdentityHash.
	checks := self checks copy.
	checks at: 3 put: (checks third copy at: 1 put: #lkNoSuchSelector; yourself).
	self assert: (VMPrimitiveOverrides primCanUnderstand: #printString in: OrderedCollection checks: checks) equals: 0
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testKeptLookups [
	"primitive_canunderstand keeps the lookups of the checks from one call to the next: a new key, a removed one, another method for a key, another superclass, another methodDict and a garbage collection are seen at the next call"

	| metaclass m1 m2 behavior checks other answers |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	"a Behavior whose class has the method lkCheck: the checks ask for that method (a Symbol is given its identity hash when first asked)"
	#lkBar basicIdentityHash.
	metaclass := Behavior newAnonymousSubclass.
	m1 := metaclass compiler compile: 'lkCheck ^ 1'.
	m2 := metaclass compiler compile: 'lkCheck ^ 2'.
	metaclass methodDict at: #lkCheck put: m1.
	behavior := metaclass basicNew.
	behavior instVarAt: 1 put: nil.
	behavior instVarAt: 2 put: (MethodDictionary new at: #lkFoo put: Object >> #yourself; yourself).
	behavior instVarAt: 3 put: Object format.
	checks := { MethodDictionary. nil. { #lkCheck. m1 }. self checks fourth. self checks fifth }.
	answers := [ { #lkFoo. #lkBar } collect: [ :each | VMPrimitiveOverrides primCanUnderstand: each in: behavior checks: checks ] ].
	self assert: answers value equals: #( true false ).
	self assert: answers value equals: #( true false ).
	"another method for the key"
	metaclass methodDict at: #lkCheck put: m2.
	self assert: answers value equals: #( nil nil ).
	metaclass methodDict at: #lkCheck put: m1.
	self assert: answers value equals: #( true false ).
	"the key removed: the lookup goes on to Behavior, ProtoObject, and does not find it"
	metaclass methodDict removeKey: #lkCheck.
	self assert: answers value equals: #( nil nil ).
	metaclass methodDict at: #lkCheck put: m1.
	self assert: answers value equals: #( true false ).
	"the same with metaclass as the anchor: the lookup fails there, for every behavior"
	checks := { MethodDictionary. metaclass. { #lkCheck. m1 }. self checks fourth. self checks fifth }.
	self assert: answers value equals: #( true false ).
	metaclass methodDict removeKey: #lkCheck.
	self assert: answers value equals: #( 0 0 ).
	metaclass methodDict at: #lkCheck put: m1.
	self assert: answers value equals: #( true false ).
	checks := { MethodDictionary. nil. { #lkCheck. m1 }. self checks fourth. self checks fifth }.
	"a new key in the dictionary of a class below the one that has the method"
	other := metaclass newAnonymousSubclass.
	behavior := other basicNew.
	behavior instVarAt: 1 put: nil.
	behavior instVarAt: 2 put: (MethodDictionary new at: #lkBar put: Object >> #yourself; yourself).
	behavior instVarAt: 3 put: Object format.
	self assert: answers value equals: #( false true ).
	other methodDict at: #lkCheck put: m2.
	self assert: answers value equals: #( nil nil ).
	other methodDict removeKey: #lkCheck.
	self assert: answers value equals: #( false true ).
	"another superclass, set in the slot"
	other instVarAt: 1 put: Behavior.
	self assert: answers value equals: #( nil nil ).
	other instVarAt: 1 put: metaclass.
	self assert: answers value equals: #( false true ).
	"another methodDict, set in the slot, with the method"
	other instVarAt: 2 put: (MethodDictionary new at: #lkCheck put: m2; yourself).
	self assert: answers value equals: #( nil nil ).
	other instVarAt: 2 put: MethodDictionary new.
	self assert: answers value equals: #( false true ).
	"objects moved by the garbage collector"
	Smalltalk garbageCollect.
	self assert: answers value equals: #( false true ).
	Smalltalk garbageCollectMost.
	self assert: answers value equals: #( false true ).
	"the image's classes, before and after a change of their class side"
	self assert: (VMPrimitiveOverrides primCanUnderstand: #lkFoo in: (self classWithClassSide: 'lkBaz ^ 3') checks: self checks) equals: true.
	behavior := self classWithClassSide: 'lkBaz ^ 3'.
	checks := self checks.
	self assert: (VMPrimitiveOverrides primCanUnderstand: #lkFoo in: behavior checks: checks) equals: true.
	behavior class methodDict at: #methodDict put: (behavior class compiler compile: 'methodDict ^ MethodDictionary new').
	self assert: (VMPrimitiveOverrides primCanUnderstand: #lkFoo in: behavior checks: checks) isNil.
	self assertCanUnderstand: behavior selector: #lkFoo.
	behavior class methodDict removeKey: #methodDict.
	self assert: (VMPrimitiveOverrides primCanUnderstand: #lkFoo in: behavior checks: checks) equals: true
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testLookupChecks [
	"lookupChecks and implementorsChecks: nil when hidden or without the primitives, else the checks of the methods of the image as they are (the package took them when it was loaded)"

	| names |
	self pharo: [
		self assert: VMPrimitiveOverrides lookupChecks isNil.
		self assert: VMPrimitiveOverrides implementorsChecks isNil ].
	VMPrimitiveOverrides hasLookup
		ifTrue: [
			self assert: VMPrimitiveOverrides lookupChecks equals: self checks.
			self assert: VMPrimitiveOverrides implementorsChecks equals: self implementorsChecks ]
		ifFalse: [
			self assert: VMPrimitiveOverrides lookupChecks isNil.
			self assert: VMPrimitiveOverrides implementorsChecks isNil ].
	names := [ :pairs | pairs collect: [ :each | each isSymbol ifTrue: [ each ] ifFalse: [ each methodClass ] ] ].
	{ self checks. self implementorsChecks } do: [ :checks |
		self assert: (checks first: 2) equals: { MethodDictionary. Behavior }.
		self assert: (names value: checks fifth) equals: { #basicIdentityHash. ProtoObject } ].
	self assert: (names value: self checks third) equals: {
			#classAndMethodFor:do:ifAbsent:. Behavior. #withAllSuperclassesDo:. Behavior. #superclass. Behavior. #compiledMethodAt:ifPresent:. Behavior. #methodDict.
			Behavior }.
	self assert: (names value: self checks fourth) equals: {
			#at:ifPresent:. MethodDictionary. #findElementOrNil:. HashedCollection. #scanFor:. MethodDictionary. #basicAt:. Object }.
	self assert: (names value: self implementorsChecks third) equals: {
			#includesSelector:. Behavior. #methodDict. Behavior. #>>. Behavior. #compiledMethodAt:. Behavior }.
	self assert: (names value: self implementorsChecks fourth) equals: {
			#includesKey:. Dictionary. #scanFor:. MethodDictionary. #basicAt:. Object. #at:. Dictionary. #at:ifAbsent:. MethodDictionary. #findElementOrNil:.
			HashedCollection }
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testLookupChecksAtStart [
	"The image may start on another VM: VMPrimitiveOverrides is registered with the SessionManager, and its startUp: sets lookupChecks and implementorsChecks again"

	| expected |
	self assert: (SessionManager default hasRegistered: #VMPrimitiveOverrides).
	expected := { VMPrimitiveOverrides lookupChecks. VMPrimitiveOverrides implementorsChecks }.
	[
	VMPrimitiveOverrides classPool at: #LookupChecks put: #( #lkJunk ).
	VMPrimitiveOverrides classPool at: #ImplementorsChecks put: #( #lkJunk ).
	VMPrimitiveOverrides startUp: true.
	self assert: { VMPrimitiveOverrides lookupChecks. VMPrimitiveOverrides implementorsChecks } equals: expected ] ensure: [ VMPrimitiveOverrides updateLookup ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testOverridesArePresent [

	#( #( Behavior canUnderstand: ) #( SystemNavigation allImplementorsOf: ) ) do: [ :each |
		self
			assert: ((Smalltalk globals at: each first) >> each second) package name
			equals: 'VM-Plugins-Primitives-Overrides' ].
	"the methods that Pharo's canUnderstand: sends: only Behavior implements them among the behaviors of the image, so the primitives read every class (Extension overrides #includesSelector: in Pharo 15: its instances are asked)"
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
	self assert: (MethodDictionary lookupSelector: #at:ifAbsent:) methodClass equals: MethodDictionary.
	self assert: (MethodDictionary lookupSelector: #at:) methodClass equals: Dictionary.
	self assert: (MethodDictionary lookupSelector: #basicAt:) methodClass equals: Object.
	self assert: (ByteSymbol lookupSelector: #basicIdentityHash) methodClass equals: ProtoObject.
	self assert: (OrderedCollection lookupSelector: #implementorsOf:checks:) package name equals: 'VM-Plugins-Primitives-Overrides-Support'.
	self assert: SystemNavigation default allBehaviors class equals: OrderedCollection.
	self assert: (OrderedCollection lookupSelector: #select:thenCollect:) methodClass equals: OrderedCollection
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testPrimitiveErrorCodes [
	"The failures of primitive_canunderstand and primitive_implementors: the argument count and the kinds of the arguments (pharo-vm, docs/UtilsPlugin.md, Primitive contract), among them a class of dictionaries that is not shaped as MethodDictionary (a byte class whose instance is its own methodDict, which the primitives once read as one)"

	| can can2 implementors implementors3 codeOf checks badChecks forged bytes |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	can := Object compiler compile: 'code: s in: b checks: c <primitive: ''primitive_canunderstand'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	can2 := Object compiler compile: 'code: s in: b <primitive: ''primitive_canunderstand'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	implementors := Object compiler compile:
		                'code: s in: b from: i to: j checks: c <primitive: ''primitive_implementors'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	implementors3 := Object compiler compile: 'code: s in: b checks: c <primitive: ''primitive_implementors'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	codeOf := [ :method :arguments | method valueWithReceiver: nil arguments: arguments ].
	#lkFoo basicIdentityHash.
	checks := self checks.
	self assert: (codeOf value: can value: { #printOn:. Object. checks }) equals: true.
	self assert: (codeOf value: can value: { #printOn:. 3. checks }) isNil.
	self assert: (codeOf value: can2 value: { #printOn:. Object }) equals: #( #failed #'bad number of arguments' ).
	self assert: (codeOf value: implementors3 value: { #printOn:. { Object }. self implementorsChecks }) equals: #( #failed #'bad number of arguments' ).
	self assert: (codeOf value: implementors value: { #lkFoo. { Object }. 1. 1. self implementorsChecks }) equals: #(  ).
	self assert: (codeOf value: implementors value: { #lkFoo. #(  ). 1. 0. self implementorsChecks }) equals: #(  ).
	self assert: (codeOf value: implementors value: { #printOn:. { 3. Object }. 2. 2. self implementorsChecks }) equals: { Object }.
	self assert: (codeOf value: implementors value: { #printOn:. { Object. 3 }. 2. 1. self implementorsChecks }) equals: #(  ).
	{ { 0. 1 }. { 1. 3 }. { 3. 1 }. { 1. nil }. { 1.0. 2 }. { 1. 2 ** 70 } } do: [ :range |
		self
			assert: (codeOf value: implementors value: { #printOn:. { Object. 3 }. range first. range last. self implementorsChecks })
			equals: #( #failed #'bad argument' ) ].
	forged := ByteArray newAnonymousSubclass.
	bytes := forged new: 64.
	9 to: 14 do: [ :index | bytes at: index put: 16rFF ].
	bytes at: 9 put: 16rF0; at: 15 put: 16r7F.
	forged methodDict: bytes.
	badChecks := {
		             nil. 3. checks asOrderedCollection. (checks copyWith: 1). (checks first: 3). (checks first: 4).
		             (checks copy at: 1 put: 3; yourself).
		             (checks copy at: 1 put: Object; yourself).
		             (checks copy at: 1 put: 3 @ 4; yourself).
		             (checks copy at: 1 put: forged; yourself).
		             (checks copy at: 2 put: 3; yourself).
		             (checks copy at: 3 put: #(  ); yourself).
		             (checks copy at: 3 put: checks third allButLast; yourself).
		             (checks copy at: 3 put: checks third , checks third; yourself).
		             (checks copy at: 3 put: (checks third copy at: 2 put: 3; yourself); yourself).
		             (checks copy at: 4 put: checks fourth asOrderedCollection; yourself).
		             (checks copy at: 5 put: nil; yourself) }.
	[
	badChecks do: [ :each |
		self assert: (codeOf value: can value: { #printOn:. Object. each }) = #( #failed #'bad argument' ) description: each printString.
		self
			assert: (codeOf value: implementors value: { #printOn:. { Object }. 1. 1. each }) = #( #failed #'bad argument' )
			description: each printString ] ] ensure: [ forged methodDict: MethodDictionary new ].
	self
		assert: (codeOf value: implementors value: { #lkFoo. OrderedCollection with: Object. 1. 1. self implementorsChecks })
		equals: #( #failed #'bad argument' )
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

{ #category : 'helpers' }
VMPrimitiveOverridesLookupTest >> orderCase: aBlock [
	"Three new classes a, b, c (a and b with lkFoo), whose class sides get the methods that aBlock compiles from the Array { a. b. c. log. compile } (the global VMPrimitiveOverridesLookupTestHolder during the case), where compile value: class value: source puts a method into a dictionary without an announcement; the implementors of lkFoo in b, a, c through OrderedCollection>>#implementorsOf:checks: and through Pharo's code, each from the same start, as { { answer. log } of the primitive's loop. { answer. log } of Pharo's code }"

	| run |
	run := [ :implementors |
	       | a b c log compile holder |
	       a := Object newAnonymousSubclass.
	       b := Object newAnonymousSubclass.
	       c := Object newAnonymousSubclass.
	       log := OrderedCollection new.
	       compile := [ :class :source |
	                  | method |
	                  method := class compiler compile: source.
	                  class methodDict at: method selector put: method.
	                  method selector flushCache ].
	       compile value: a value: 'lkFoo ^ 1'.
	       compile value: b value: 'lkFoo ^ 2'.
	       holder := { a. b. c. log. compile }.
	       Smalltalk globals at: #VMPrimitiveOverridesLookupTestHolder put: holder.
	       aBlock value: holder.
	       {
		       (self answerOf: [
			        (implementors value: (OrderedCollection with: b with: a with: c)) asArray collect: [ :each |
				        { ({ a. b. c } indexOf: each methodClass). each selector } ] ]).
		       log asArray } ].
	^ [
	  {
		  (run value: [ :behaviors | behaviors implementorsOf: #lkFoo checks: self implementorsChecks ]).
		  (run value: [ :behaviors | self pharo: [ behaviors select: [ :class | class includesSelector: #lkFoo ] thenCollect: [ :class | class >> #lkFoo ] ] ]) } ]
		  ensure: [ Smalltalk globals removeKey: #VMPrimitiveOverridesLookupTestHolder ifAbsent: [  ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testImplementorsOrder [
	"OrderedCollection>>#select:thenCollect: sends includesSelector: and then >> to each element in turn: the loop of the primitive sends them in the same order, so the log of class sides that override them, the first error, and the methods that their side effects add or remove in the elements after them come out the same"

	| cases |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	cases := {
		         [ :h |
		         (h at: 5) value: (h at: 1) class value: 'includesSelector: s (Smalltalk at: #VMPrimitiveOverridesLookupTestHolder) fourth add: #incA. ^ super includesSelector: s'.
		         (h at: 5) value: (h at: 2) class value: '>> s (Smalltalk at: #VMPrimitiveOverridesLookupTestHolder) fourth add: #gtB. ^ super >> s' ].
		         [ :h |
		         (h at: 5) value: (h at: 1) class value: 'includesSelector: s self error: ''includesSelector: of a'''.
		         (h at: 5) value: (h at: 2) class value: '>> s self error: ''>> of b''' ].
		         [ :h |
		         (h at: 5) value: (h at: 1) class value:
			         'includesSelector: s | h | h := Smalltalk at: #VMPrimitiveOverridesLookupTestHolder. h fifth value: h third value: ''lkFoo ^ 3''. ^ super includesSelector: s' ].
		         [ :h |
		         (h at: 5) value: (h at: 2) class value:
			         '>> s | h | h := Smalltalk at: #VMPrimitiveOverridesLookupTestHolder. h first methodDict removeKey: #lkFoo. #lkFoo flushCache. ^ super >> s' ].
		         [ :h |
		         (h at: 5) value: (h at: 2) class value:
			         '>> s | h | h := Smalltalk at: #VMPrimitiveOverridesLookupTestHolder. h fifth value: h third value: ''lkFoo ^ 3''. ^ super >> s' ].
		         [ :h |
		         (h at: 5) value: (h at: 2) class value:
			         'compiledMethodAt: s | h | h := Smalltalk at: #VMPrimitiveOverridesLookupTestHolder. h fourth add: #cmB. h fifth value: h third value: ''lkFoo ^ 3''. ^ super compiledMethodAt: s' ].
		         [ :h | "none: the primitive selects b and a" ] }.
	cases doWithIndex: [ :each :index |
		| answers |
		answers := self orderCase: each.
		self assert: answers first = answers last description: [ 'case ' , index printString , ': ' , answers printString ] ].
	self assert: (self orderCase: cases first) first equals: #( #( #( 2 #lkFoo ) #( 1 #lkFoo ) ) #( #gtB #incA ) ).
	self assert: (self orderCase: cases last) first equals: #( #( #( 2 #lkFoo ) #( 1 #lkFoo ) ) #(  ) )
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testImplementorsOfSmallEnvironments [
	"allImplementorsOf: sends allBehaviors once, and below implementorsMinimum behaviors it runs Pharo's expression (the fixed cost of a call of the primitive is more than its sends), with the same answers"

	| environment class navigation count behaviors |
	self assert: VMPrimitiveOverrides implementorsMinimum equals: (Smalltalk vm isRunningCogit ifTrue: [ 48 ] ifFalse: [ 8 ]).
	count := 0.
	behaviors := OrderedCollection new.
	class := Object newAnonymousSubclass.
	class compile: 'allBehaviors ^ (Smalltalk at: #VMPrimitiveOverridesLookupTestHolder) value'.
	environment := class new.
	navigation := SystemNavigation new environment: environment; yourself.
	[
	Smalltalk globals at: #VMPrimitiveOverridesLookupTestHolder put: [
		count := count + 1.
		behaviors copy ].
	{ 4. 7. 8. 9. 47. 48. 49. 100 } do: [ :size |
		behaviors := (SystemNavigation default allBehaviors first: size) asOrderedCollection.
		#( #printOn: #new #lkNoSuchSelector ) do: [ :selector |
			| answer |
			count := 0.
			answer := navigation allImplementorsOf: selector.
			self assert: count equals: 1.
			self assert: (self sameElements: answer as: (self pharo: [ navigation allImplementorsOf: selector ])).
			self assertImplementorsOf: selector in: behaviors ] ] ] ensure: [
		Smalltalk globals removeKey: #VMPrimitiveOverridesLookupTestHolder ifAbsent: [  ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testSelectorWithItsOwnHash [
	"MethodDictionary>>#scanFor: sends basicIdentityHash to the selector: for a selector whose class overrides it, the primitives answer nil, and the answers are Pharo's, which looks for it where that method says"

	| keyClass key holder behaviors |
	keyClass := Object newAnonymousSubclass.
	keyClass compile: 'basicIdentityHash ^ 7'.
	"MethodDictionary>>#at:put: sends it to the key"
	keyClass compile: 'flushCache'.
	holder := Object newAnonymousSubclass.
	"a key with a header hash (which the primitive of ProtoObject>>#basicIdentityHash gives) that puts it elsewhere than 7 does"
	[
	key := keyClass new.
	((ProtoObject >> #basicIdentityHash) valueWithReceiver: key arguments: #(  )) \\ holder methodDict basicSize = (7 \\ holder methodDict basicSize) ] whileTrue.
	holder methodDict at: key put: Object >> #yourself.
	VMPrimitiveOverrides hasLookup ifTrue: [
		self assert: (self primCanUnderstand: key in: holder) isNil.
		self assert: (self primImplementorsOf: key in: { holder. Object }) isNil.
		self assert: (self primCanUnderstand: #printOn: in: holder) equals: true ].
	self assertCanUnderstand: holder selector: key.
	self assertCanUnderstand: holder class selector: key.
	self assert: (holder new respondsTo: key) equals: (self pharo: [ holder new respondsTo: key ]).
	behaviors := OrderedCollection withAll: { Object. holder. holder class }.
	self assertImplementorsOf: key in: behaviors.
	"the same key, its class without the method: the key is now looked for where its header hash says, and is not there"
	keyClass removeSelector: #basicIdentityHash.
	VMPrimitiveOverrides hasLookup ifTrue: [ self assert: (self primCanUnderstand: key in: holder) equals: false ].
	self assertCanUnderstand: holder selector: key.
	self assertImplementorsOf: key in: behaviors
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testKeptFailedLookups [
	"primitive_canunderstand keeps the lookups that failed too (a class side that overrides superclass, a nil methodDict, a key with a nil method, a chain without the methods), and sees when they no longer fail"

	| classes class subclass method dictionary metaclass behavior answers |
	VMPrimitiveOverrides hasLookup ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ].
	classes := self classesWithClassSide: 'superclass ^ superclass'.
	class := classes first.
	subclass := classes last.
	3 timesRepeat: [
		self assert: (self primCanUnderstand: #lkFoo in: subclass) isNil.
		self assert: (self primCanUnderstand: #printOn: in: class) isNil.
		self assertCanUnderstand: subclass selector: #lkFoo ].
	method := class class methodDict at: #superclass.
	class class methodDict removeKey: #superclass.
	#superclass flushCache.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) equals: true.
	self assert: (self primCanUnderstand: #printOn: in: class) equals: true.
	class class methodDict at: #superclass put: method.
	#superclass flushCache.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) isNil.
	"a metaclass whose methodDict is nil"
	class class methodDict removeKey: #superclass.
	dictionary := class class methodDict.
	class class instVarAt: 2 put: nil.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) isNil.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) isNil.
	class class instVarAt: 2 put: dictionary.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) equals: true.
	"a key with a nil method where the probe stops, then its method again"
	class class methodDict at: #superclass put: method.
	class class methodDict array at: (class class methodDict scanFor: #superclass) put: nil.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) isNil.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) isNil.
	class class methodDict array at: (class class methodDict scanFor: #superclass) put: Behavior >> #superclass.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) equals: true.
	class class methodDict removeKey: #superclass.
	self assert: (self primCanUnderstand: #lkFoo in: subclass) equals: true.
	"a class with no superclass: the lookup fails at the end of its chain, until it has one again (no message is sent to its instance meanwhile: the VM would not find doesNotUnderstand:)"
	metaclass := Behavior newAnonymousSubclass.
	behavior := metaclass basicNew.
	behavior instVarAt: 1 put: nil; instVarAt: 2 put: MethodDictionary new; instVarAt: 3 put: Object format.
	metaclass instVarAt: 1 put: nil.
	answers := (1 to: 3) collect: [ :each | self primCanUnderstand: #lkFoo in: behavior ].
	metaclass instVarAt: 1 put: Behavior.
	answers := answers copyWith: (self primCanUnderstand: #lkFoo in: behavior).
	self assert: answers equals: #( nil nil nil false )
]

{ #category : 'tests' }
VMPrimitiveOverridesLookupTest >> testDeepChains [
	"Chains of anonymous subclasses of Object: the lookups of the checks from their metaclasses are as long as the chain and 6 more; the primitive keeps up to 64 levels, and answers nil beyond"

	| deep answers |
	deep := Object.
	answers := Dictionary new.
	1 to: 70 do: [ :depth |
		deep := deep newAnonymousSubclass.
		(#( 30 40 57 59 70 ) includes: depth) ifTrue: [
			VMPrimitiveOverrides hasLookup ifTrue: [ answers at: depth put: (self primCanUnderstand: #yourself in: deep) ].
			#( #yourself #lkNoSuchSelector ) do: [ :selector | self assertCanUnderstand: deep selector: selector ] ] ].
	VMPrimitiveOverrides hasLookup ifTrue: [
		self assert: (answers at: 30) equals: true.
		self assert: (answers at: 40) equals: true.
		self assert: (answers at: 57) equals: true.
		self assert: (answers at: 70) isNil ]
]
