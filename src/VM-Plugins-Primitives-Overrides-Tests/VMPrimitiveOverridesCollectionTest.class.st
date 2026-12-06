"
I check the overrides of the enumerations of hashed collections that build a new one (`VMPrimitiveCollectionOverrides`, package `VM-Plugins-Primitives-Overrides-Collections`) against Pharo's code, which the same overrides run with the switch `VMPrimitiveCollectionOverrides active` false (`pharo:`).

`testDifferential` builds Dictionaries, IdentityDictionaries, Sets, IdentitySets, Bags and IdentityBags of 0 to 300 keys (SmallIntegers in order and scattered, ByteStrings, ByteSymbols, Floats, LargeIntegers, nil, and mixes of them; for the dictionaries, values nil, shared or distinct; for the bags, elements that occur 1 to 3 times), in several ways (grown from `new`, `new:` their size, `new:` four times their size, with as many other keys added then removed), and runs each enumeration both ways with blocks that select every element, none, about half, or nil, and log their arguments; the enumerations of sets and bags that collect values (`Set>>#select:thenCollect:`, `#reject:thenCollect:`, `Bag>>#collect:`) collect the elements, or values of which few are distinct, or more than 64 distinct values with repetitions, among them equal values of two classes (1 and 1.0, `collapse:into:`). The answers must be equal and of the same class, hold the same keys with the same values, the same elements, the same occurrences (the same objects), new associations where Pharo's code makes new ones (`select:` copies, `collect:`, `select:thenCollect:` and `reject:thenCollect:` make new ones; `associationsSelect:` keeps the receiver's), find every element they hold, and leave the receiver as it was; the blocks must be sent the same arguments in the same order. Only the order in which an answer enumerates its elements may differ.

`testClustering` counts the comparisons of keys (`VMPrimitiveOverridesHashedKey`) in a case where Pharo's code goes quadratic at a small size: a receiver of capacity 2,213 (2 * 1,097 + 19, both in Pharo's table of primes) whose hashes lie below 2 * 2,213. `testCapacities` checks that the answers of the overrides are as large as Pharo's (those that collect repeated values at most 8 times as large), `testSubclasses` that the other classes (PluggableDictionary and PluggableSet, which keep their blocks, WeakValueDictionary, KeyedTree, WeakSet) get Pharo's answers, slot for slot. `testErrors`, `testNonBoolean` and `testReceiverChanged` cover blocks that fail, answer what is not a Boolean, or add elements to the receiver. `testTinyReceiversRunPharosCode` checks that receivers of fewer than 4 keys (Bag>>#collect: 16) run Pharo's code after a test of their size only, and `testPharosCodeInTheOverrides` that the copies of Pharo's code in the overrides (small receivers, the other classes, the switch false) answer what Pharo's methods themselves answer, run without being installed (`pharosMethod:for:`), slot for slot, with the same arguments to the blocks. `testSwitch`, `testLoadDoits`, `testPackages` and `testWithoutItsSupport` check the switch, the doits of the baseline, the packages, and that the overrides run Pharo's code once `VM-Plugins-Primitives-Overrides-Collections-Support` is removed.
"
Class {
	#name : 'VMPrimitiveOverridesCollectionTest',
	#superclass : 'TestCase',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> assertAnswer: actual equals: expected receiver: receiver [
	"The same class and size, equal; for dictionaries the same keys with the same values (the same objects), the associations new where Pharo's are new, the receiver's where Pharo's are the receiver's (unless receiver is nil: two receivers were changed); for sets the same elements (the same objects); for bags the same occurrences of the same objects; every element found in the answer"

	self assert: actual class identicalTo: expected class.
	self assert: actual size equals: expected size.
	self assert: actual equals: expected.
	(expected isKindOf: Dictionary) ifTrue: [
		expected associationsDo: [ :assoc |
			| mine |
			mine := actual associationAt: assoc key.
			self assert: mine value identicalTo: assoc value.
			self assert: (actual includesKey: assoc key).
			(receiver notNil and: [ receiver includesKey: assoc key ]) ifTrue: [
				self
					assert: mine == (receiver associationAt: assoc key)
					equals: assoc == (receiver associationAt: assoc key) ] ].
		actual keysDo: [ :key | self assert: (expected includesKey: key) ].
		^ self assert: actual keys asSet size equals: actual size ].
	(expected isKindOf: Set) ifTrue: [
		expected do: [ :each |
			self assert: (actual includes: each).
			self assert: (actual like: each) identicalTo: each ].
		^ actual do: [ :each | self assert: (expected includes: each) ] ].
	(self contentsOf: expected) keysAndValuesDo: [ :each :count |
		self assert: (actual occurrencesOf: each) equals: count.
		self assert: ((self contentsOf: actual) associationAt: each) key identicalTo: each ].
	(self contentsOf: actual) keysDo: [ :each | self assert: (expected includes: each) ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> assertRun: actual equals: expected for: operation receiver: receiver [
	"The same answer (or error) and the same log. collect:thenSelect: of a dictionary or a bag selects in the answer of collect:, which may enumerate its elements in another order: there the log of the selection is compared as a Bag, and an error by its class only (the element that raises it may be another)"

	| split error |
	error := expected first isArray and: [ expected first notEmpty and: [ expected first first == #error ] ].
	(operation key == #collect:thenSelect: and: [ receiver isNil or: [ receiver isDictionary or: [ receiver isKindOf: Bag ] ] ])
		ifTrue: [
			split := [ :log |
			         | index |
			         index := log findFirst: [ :each | each isAssociation and: [ each key == #select ] ].
			         index = 0
				         ifTrue: [ { log. #(  ) } ]
				         ifFalse: [ { (log first: index - 1). (log allButFirst: index - 1) } ] ].
			self assert: (split value: actual second) first equals: (split value: expected second) first.
			error
				ifTrue: [
					self assert: actual first first identicalTo: #error.
					^ self assert: actual first second identicalTo: expected first second ]
				ifFalse: [ self assert: (split value: actual second) second asBag equals: (split value: expected second) second asBag ] ]
		ifFalse: [ self assert: actual second equals: expected second ].
	error
		ifTrue: [ self assert: actual first equals: expected first ]
		ifFalse: [ self assertAnswer: actual first equals: expected first receiver: receiver ]
]

{ #category : 'asserting' }
VMPrimitiveOverridesCollectionTest >> assertCapacityOf: block [
	"The answer of block, which collects values, with the overrides: as large as Pharo's"

	self assert: (self snapshotOf: (self ours: block)) second equals: (self snapshotOf: (self pharo: block)) second
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> bagsOf: keys class: aClass [
	"Bags of aClass holding keys, some of them 2 or 3 times, built in two ways"

	^ {
		  (aClass new).
		  (aClass withAll: keys) } collectWithIndex: [ :bag :way |
		  way = 1 ifTrue: [ bag addAll: keys ].
		  keys doWithIndex: [ :key :i | bag add: key withOccurrences: i \\ 3 ].
		  bag ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> collapse: anObject into: count [
	"One of count values, from the hash of anObject: an integer from 0 to count - 1, or the Float equal to it (1 = 1.0, with the same hash), so that equal values of two classes come in an order that depends on the receiver"

	| hash value |
	hash := anObject hash.
	value := hash \\ count.
	^ (hash // count) odd
		  ifTrue: [ value asFloat ]
		  ifFalse: [ value ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> contentsOf: aBag [
	"The dictionary of aBag (Bag>>#contents answers the bag itself in Pharo 12)"

	^ aBag instVarNamed: 'contents'
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> dictionariesOf: keys class: aClass [
	"Dictionaries of aClass holding keys, built in four ways, so that their capacities differ"

	| values others |
	values := keys collectWithIndex: [ :key :i |
		          #( nil 7 #shared ) at: i \\ 3 + 1 ].
	values := values collectWithIndex: [ :v :i |
		          v == #shared
			          ifTrue: [ 'shared' ]
			          ifFalse: [ v ifNotNil: [ i -> v ] ] ].
	others := keys collectWithIndex: [ :key :i | 'vmCollectionOther' , i printString ].
	^ {
		  (aClass new).
		  (aClass new: keys size).
		  (aClass new: keys size * 4).
		  (aClass new) } collectWithIndex: [ :d :way |
		  way = 4 ifTrue: [ others do: [ :key | d at: key put: key ] ].
		  keys with: values do: [ :key :value | d at: key put: value ].
		  way = 4 ifTrue: [ others do: [ :key | d removeKey: key ] ].
		  d ]
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> dictionaryOperations [
	"Each enumeration of a dictionary: a block of the receiver, a choice (a block of a value, the selection) and a log of the arguments of its blocks"

	^ {
		  (#collect: -> [ :d :choice :log | d collect: [ :v | log add: v. v ] ]).
		  (#select: -> [ :d :choice :log | d select: [ :v | log add: v. choice value: v ] ]).
		  (#reject: -> [ :d :choice :log | d reject: [ :v | log add: v. choice value: v ] ]).
		  (#associationsSelect: -> [ :d :choice :log | d associationsSelect: [ :a | log add: a. choice value: a value ] ]).
		  (#select:thenCollect: -> [ :d :choice :log |
		   d
			   select: [ :v | log add: v. choice value: v ]
			   thenCollect: [ :v | log add: #collect -> v. v ] ]).
		  (#reject:thenCollect: -> [ :d :choice :log |
		   d
			   reject: [ :v | log add: v. choice value: v ]
			   thenCollect: [ :v | log add: #collect -> v. v ] ]).
		  (#collect:thenSelect: -> [ :d :choice :log |
		   d
			   collect: [ :v | log add: v. v ]
			   thenSelect: [ :v | log add: #select -> v. choice value: v ] ]) }
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> keySets: random [
	"Lists of distinct keys, of the kinds a hashed collection meets"

	^ #( 0 1 2 3 4 5 7 10 17 64 100 300 ) flatCollect: [ :n |
		  {
			  (1 to: n) asArray.
			  ((1 to: n) collect: [ :i | random nextInteger: 1000000000 ]) asSet asArray.
			  ((1 to: n) collect: [ :i | i printString ]).
			  ((1 to: n) collect: [ :i | ('vmCollectionKey' , i printString) asSymbol ]).
			  ((1 to: n) collect: [ :i | i / 7.0 ]).
			  ((1 to: n) collect: [ :i | (2 raisedTo: 64) + i ]).
			  (((1 to: n) collect: [ :i |
				    {
					    i.
					    i printString.
					    ('vmCollectionKey' , i printString) asSymbol.
					    (i + 0.5) } at: i \\ 4 + 1 ]) , (n > 3
				    ifTrue: [ { nil } ]
				    ifFalse: [ #(  ) ])) } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> ours: aBlock [
	"The value of aBlock run by the overrides' own way (the switch true)"

	^ VMPrimitiveCollectionOverrides active: true during: aBlock
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> pharo: aBlock [
	"The value of aBlock run by Pharo's code (the switch false)"

	^ VMPrimitiveCollectionOverrides active: false during: aBlock
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> receiversOf: keys [
	"Every receiver the overrides take, of keys: classes -> collections"

	^ {
		  ({ Dictionary. IdentityDictionary } -> [ :class | self dictionariesOf: keys class: class ]).
		  ({ Set. IdentitySet } -> [ :class | self setsOf: keys class: class ]).
		  ({ Bag. IdentityBag } -> [ :class | self bagsOf: keys class: class ]) } flatCollect: [ :each |
		  each key flatCollect: [ :class | each value value: class ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> run: operation on: receiver choice: choice [
	"The answer of operation on receiver and the log of its blocks, or the error it raised"

	| log answer |
	log := OrderedCollection new.
	answer := [ operation value value: receiver value: choice value: log ]
		          on: Error
		          do: [ :error | { #error. error class. error messageText } ].
	^ { answer. log asArray }
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> simpleReceivers: n [
	"A receiver of each class the overrides take, grown from new: the integers 1 to n, as keys and values of the dictionaries"

	^ {
		  Dictionary.
		  IdentityDictionary.
		  Set.
		  IdentitySet.
		  Bag.
		  IdentityBag } collect: [ :class |
		  | receiver |
		  receiver := class new.
		  (class includesBehavior: Dictionary)
			  ifTrue: [ 1 to: n do: [ :i | receiver at: i put: i ] ]
			  ifFalse: [ 1 to: n do: [ :i | receiver add: i ] ].
		  receiver ]
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> setOperations [
	"Each enumeration of a set or a bag: a block of the receiver, a choice (a block of an element, the selection) and a log of the arguments of its blocks. The values collected are the elements, or few distinct values (collapse:into: 5, which never leave the table Pharo's code grows), or more than 64 distinct values with repetitions (collapse:into: 150), among them equal values of two classes, 1 and 1.0, of which the answer keeps the first; Set>>#collect: is Pharo's, and is run both ways too"

	^ {
		  (#select: -> [ :s :choice :log | s select: [ :x | log add: x. choice value: x ] ]).
		  (#reject: -> [ :s :choice :log | s reject: [ :x | log add: x. choice value: x ] ]).
		  (#collect:thenSelect: -> [ :s :choice :log |
		   s
			   collect: [ :x | log add: x. x ]
			   thenSelect: [ :x | log add: #select -> x. choice value: x ] ]).
		  (#collect: -> [ :s :choice :log | s collect: [ :x | log add: x. x ] ]).
		  (#collect: -> [ :s :choice :log | s collect: [ :x | log add: x. self collapse: x into: 5 ] ]).
		  (#collect: -> [ :s :choice :log | s collect: [ :x | log add: x. self collapse: x into: 150 ] ]).
		  (#select:thenCollect: -> [ :s :choice :log |
		   s
			   select: [ :x | log add: x. choice value: x ]
			   thenCollect: [ :x | log add: #collect -> x. x ] ]).
		  (#select:thenCollect: -> [ :s :choice :log |
		   s
			   select: [ :x | log add: x. choice value: x ]
			   thenCollect: [ :x | log add: #collect -> x. self collapse: x into: 5 ] ]).
		  (#select:thenCollect: -> [ :s :choice :log |
		   s
			   select: [ :x | log add: x. choice value: x ]
			   thenCollect: [ :x | log add: #collect -> x. self collapse: x into: 150 ] ]).
		  (#reject:thenCollect: -> [ :s :choice :log |
		   s
			   reject: [ :x | log add: x. choice value: x ]
			   thenCollect: [ :x | log add: #collect -> x. x ] ]).
		  (#reject:thenCollect: -> [ :s :choice :log |
		   s
			   reject: [ :x | log add: x. choice value: x ]
			   thenCollect: [ :x | log add: #collect -> x. self collapse: x into: 150 ] ]) }
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> setsOf: keys class: aClass [
	"Sets of aClass holding keys, built in three ways, so that their capacities differ"

	| others |
	others := keys collectWithIndex: [ :key :i | 'vmCollectionOther' , i printString ].
	^ {
		  (aClass new).
		  (aClass new: keys size * 4).
		  (aClass new) } collectWithIndex: [ :s :way |
		  way = 3 ifTrue: [ s addAll: others ].
		  s addAll: keys.
		  way = 3 ifTrue: [ s removeAll: others ].
		  s ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> snapshotOf: aCollection [
	"The associations of a dictionary themselves, the elements of a set, the associations of the contents of a bag, in the order of their slots, with the capacity"

	(aCollection isKindOf: Dictionary) ifTrue: [ ^ { aCollection associations. aCollection capacity } ].
	(aCollection isKindOf: Set) ifTrue: [ ^ { aCollection asArray. aCollection capacity } ].
	^ {
		  (self contentsOf: aCollection) associations.
		  (self contentsOf: aCollection) capacity }
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testCapacities [
	"The answers of the overrides are as large as Pharo's (VMPrimitiveCollectionOverrides class>>#presize:toHold: follows HashedCollection>>#fullCheck and #grow), for every size up to 300 and around the capacities of Pharo's table up to 70,241; with the switch nil (VM-Plugins-Primitives-Overrides-Collections-Support removed) they are Pharo's, slot for slot. The answers that collect values (Set>>#select:thenCollect:, #reject:thenCollect:, Bag>>#collect:: collapsing), which grow sooner when they cluster (VMPrimitiveCollectionOverrides class>>#clusterOf:at:), end as large as Pharo's too (fit:from:), also when the values are all distinct at first, then all equal"

	| sizes |
	self timeLimit: 120 seconds.
	sizes := (0 to: 300) asOrderedCollection.
	#( 1097 2213 5051 11587 26627 70241 ) do: [ :capacity |
		| limit |
		limit := capacity - (capacity // 4).
		sizes addAll: { (limit - 1). limit. (limit + 1) } ].
	sizes do: [ :n |
		(self simpleReceivers: n) do: [ :receiver |
			| blocks collapsing |
			blocks := OrderedCollection new.
			collapsing := OrderedCollection new.
			blocks
				add: [ receiver select: [ :v | true ] ];
				add: [ receiver reject: [ :v | v > 1 ] ].
			receiver isDictionary
				ifTrue: [
					blocks
						add: [ receiver collect: [ :v | v ] ];
						add: [ receiver associationsSelect: [ :a | true ] ];
						add: [ receiver select: [ :v | true ] thenCollect: [ :v | v ] ];
						add: [ receiver reject: [ :v | false ] thenCollect: [ :v | v ] ] ]
				ifFalse: [
					blocks add: [ receiver collect: [ :v | self collapse: v into: 5 ] ].
					(receiver isKindOf: Set)
						ifTrue: [ blocks add: [ receiver collect: [ :v | v ] ] ]
						ifFalse: [ collapsing add: [ receiver collect: [ :v | v ] ] ].
					collapsing
						add: [ receiver select: [ :v | true ] thenCollect: [ :v | v ] ];
						add: [ receiver reject: [ :v | false ] thenCollect: [ :v | v + 1 ] ];
						add: [ receiver collect: [ :v | self collapse: v into: 150 ] ];
						add: [ receiver select: [ :v | v > 1 ] thenCollect: [ :v | self collapse: v into: 70 ] ];
						add: [ receiver select: [ :v | v > 1 ] thenCollect: [ :v | self collapse: v into: 150 ] ];
						add: [ receiver reject: [ :v | false ] thenCollect: [ :v | v // 3 ] ] ].
			blocks , collapsing do: [ :block |
				| expected mine pharo |
				expected := self pharo: block.
				mine := (self snapshotOf: (self ours: block)) second.
				pharo := (self snapshotOf: expected) second.
				self assert: mine equals: pharo.
				n < 100 ifTrue: [
					self assert: (self snapshotOf: (VMPrimitiveCollectionOverrides active: nil during: block)) equals: (self snapshotOf: expected) ] ] ] ].
		"values all distinct at first, then all equal: the answer grows only for the distinct ones"
		(self simpleReceivers: 5000) do: [ :receiver |
			receiver isDictionary ifFalse: [
				| block |
				block := [
				         | seen |
				         seen := 0.
				         receiver
					         select: [ :v | true ]
					         thenCollect: [ :v |
						         (seen := seen + 1) <= 300
							         ifTrue: [ v ]
							         ifFalse: [ 0 ] ] ].
				self assertCapacityOf: block.
				(receiver isKindOf: Bag) ifTrue: [
					block := [
					         | seen |
					         seen := 0.
					         receiver collect: [ :v |
						         (seen := seen + 1) <= 300
							         ifTrue: [ v ]
							         ifFalse: [ 0 ] ] ].
					self assertCapacityOf: block ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testClustering [
	"1,300 keys whose hashes are 7,919 i mod 2 * 2,213, in a Dictionary, a Set or a Bag of 2,213 slots (the Dictionary grown to it, the others made by new: 1,300): Pharo's code adds them in the order of the receiver's slots to a table of 1,097 slots (2,213 = 2 * 1,097 + 19), whose first slots then receive the keys of two sweeps of the receiver, and every later key walks the cluster they make: 11,557 comparisons of keys for Dictionary>>#collect:, where the receiver's construction made 663. The overrides that presize compare keys at most as often as that construction did, plus what the first 64 elements cost in tables of up to 97 slots (at most 64 * 64 / 2 comparisons; 116 for a Dictionary or a Set here, 344 for a Bag), a tenth of Pharo's count at most, and none in an IdentityDictionary, an IdentitySet or an IdentityBag (which compare their keys by identity, without =). The enumerations that collect values (Set>>#select:thenCollect:, #reject:thenCollect:, Bag>>#collect:) compare them at most as often as Pharo's code at this size, where the clusters are tens of slots long (testCollectedValuesDoNotCluster checks larger sizes). Set>>#collect: is Pharo's, which makes its answer of the receiver's size: it is only checked to compare as few keys, as are selections of 5 in 6 and 2 in 3 of the keys by select:thenCollect: and reject:thenCollect:"

	| counter keys |
	counter := { 0 }.
	keys := (1 to: 1300) collect: [ :i | VMPrimitiveOverridesHashedKey hash: i * 7919 \\ (2 * 2213) counter: counter ].
	{ Dictionary. IdentityDictionary. Set. IdentitySet. Bag. IdentityBag } do: [ :class |
		| receiver built operations |
		counter at: 1 put: 0.
		receiver := class new.
		(class includesBehavior: Dictionary)
			ifTrue: [
				keys do: [ :key | receiver at: key put: key hash ].
				self assert: receiver capacity equals: 2213.
				operations := {
					              [ :d | d collect: [ :v | v ] ].
					              [ :d | d select: [ :v | true ] ].
					              [ :d | d reject: [ :v | false ] ].
					              [ :d | d associationsSelect: [ :a | true ] ].
					              [ :d | d select: [ :v | true ] thenCollect: [ :v | v ] ].
					              [ :d | d reject: [ :v | false ] thenCollect: [ :v | v ] ] } ]
			ifFalse: [
				receiver := class new: keys size.
				keys do: [ :key | receiver add: key ].
				self assert: (self snapshotOf: receiver) second equals: 2213.
				operations := (class includesBehavior: Bag)
					              ifTrue: [
						              {
							              [ :b | b select: [ :x | true ] ].
							              [ :b | b reject: [ :x | false ] ].
							              [ :b | b collect: [ :x | x ] ] } ]
					              ifFalse: [
						              {
							              [ :s | s select: [ :x | true ] ].
							              [ :s | s reject: [ :x | false ] ].
							              [ :s | s select: [ :x | true ] thenCollect: [ :x | x ] ].
							              [ :s | s reject: [ :x | false ] thenCollect: [ :x | x ] ].
							              [ :s | s collect: [ :x | x ] ].
							              "most of them, the case that an estimate of the distinct values got wrong"
							              [ :s | s select: [ :x | x hash \\ 6 ~= 0 ] thenCollect: [ :x | x ] ].
							              [ :s | s reject: [ :x | x hash \\ 3 = 0 ] thenCollect: [ :x | x ] ] } ] ].
		built := counter first.
		operations doWithIndex: [ :operation :index |
			| expected actual pharo ours |
			counter at: 1 put: 0.
			expected := self pharo: [ operation value: receiver ].
			pharo := counter first.
			counter at: 1 put: 0.
			actual := self ours: [ operation value: receiver ].
			ours := counter first.
			self assert: actual equals: expected.
			((class includesBehavior: Bag) ifTrue: [ index = 3 ] ifFalse: [ index > 2 and: [ index ~= 5 ] ])
				ifTrue: [
					"the enumerations that collect values add them as Pharo's code does, and grow their answer sooner only when a cluster is longer than a sixteenth of its capacity (VMPrimitiveCollectionOverrides class>>#clusterOf:at:): at this size they compare keys at most as often as Pharo's code (Set>>#select:thenCollect: 7,515 of 11,557, Bag>>#collect: 7,051 of 11,996; testCollectedValuesDoNotCluster for larger sizes)"
					self assert: ours <= pharo ]
				ifFalse: [
					self assert: ours <= (built + 2048).
					((#( #Dictionary #Set #Bag ) includes: class name) and: [ class ~~ Set or: [ index < 5 ] ]) ifTrue: [
						self assert: pharo > (10 * built).
						self assert: pharo > (10 * ours) ] ] ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> pharosCapacityFor: size from: initialCapacity [
	"The capacity that Pharo's code gives a table of initialCapacity once size distinct elements were added to it one by one (HashedCollection>>#fullCheck, #grow)"

	| capacity |
	capacity := initialCapacity.
	[ size > (capacity - (capacity // 4 max: 1)) ] whileTrue: [ capacity := HashTableSizes atLeast: capacity * 2 ].
	^ capacity
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testCollectedValuesDoNotCluster [
	"Sizes where Pharo's code is quadratic: 100,000 keys whose hashes are those of the SmallIntegers 1 to 100,000 (hashMultiply), in a Set, a Bag and a Bag where each occurs 3 times, collected as keys whose hashes are those of x, x negated, 2 x and x + 1,000, all or 5 in 6 of them (the cases of Set>>#select:thenCollect: of 1,000,000 SmallIntegers, 125 s with Pharo's code, x negated 124 s, 5 in 6 133 s, Bag>>#collect: 11.4 s). Pharo's code compares such keys up to 920 times per value collected by Bag>>#collect: here (not run: it takes seconds to minutes; see the commit); the overrides at most 8 times per value collected (the evaluations of the block; 5.8 for Bag>>#collect: of x + 1,000, where Pharo's code compares them 497 times), and their answers are as large as Pharo's (pharosCapacityFor:from:)"

	| counter keys n hashes |
	self timeLimit: 120 seconds.
	n := 100000.
	counter := { 0 }.
	keys := (1 to: n) collect: [ :i | VMPrimitiveOverridesHashedKey hash: i hash counter: counter ].
	hashes := {
		          ('x' -> [ :i | i hash ]).
		          ('x negated' -> [ :i | i negated hash ]).
		          ('2 x' -> [ :i | (2 * i) hash ]).
		          ('x + 1000' -> [ :i | (i + 1000) hash ]) }.
	{ Set. Bag. #triple } do: [ :kind |
		| receiver |
		receiver := (kind == Set ifTrue: [ Set ] ifFalse: [ Bag ]) new.
		keys do: [ :key | receiver add: key withOccurrences: (kind == #triple ifTrue: [ 3 ] ifFalse: [ 1 ]) ].
		hashes do: [ :mapping |
			| values value operations |
			values := IdentityDictionary new: n.
			keys doWithIndex: [ :key :i | values at: key put: (VMPrimitiveOverridesHashedKey hash: (mapping value value: i) counter: counter) ].
			value := [ :x | values at: x ].
			operations := kind == Set
				              ifTrue: [
					              {
						              ('select:thenCollect:' -> [ receiver select: [ :x | true ] thenCollect: value ]).
						              ('select:thenCollect: 5 in 6' -> [ receiver select: [ :x | x hash \\ 6 ~= 0 ] thenCollect: value ]).
						              ('reject:thenCollect: 1 in 6' -> [ receiver reject: [ :x | x hash \\ 6 = 0 ] thenCollect: value ]) } ]
				              ifFalse: [ { ('collect:' -> [ receiver collect: value ]) } ].
			operations do: [ :operation |
				| answer table |
				counter at: 1 put: 0.
				answer := self ours: operation value.
				table := answer isDictionary | (answer isKindOf: Set)
					         ifTrue: [ answer ]
					         ifFalse: [ self contentsOf: answer ].
				self
					assert: counter first <= (8 * receiver size)
					description: kind printString , ' ' , operation key , ' ' , mapping key , ': ' , counter first printString , ' comparisons for ' , receiver size printString , ' values'.
				self assert: table capacity equals: (self pharosCapacityFor: table size from: ((answer isKindOf: Set)
							  ifTrue: [ Set new capacity ]
							  ifFalse: [ (self contentsOf: Bag new) capacity ])) ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testClusteringOfCollectedValues [
	"The enumerations that collect values (Set>>#select:thenCollect:, #reject:thenCollect:, Bag>>#collect:) over a receiver of 2,213 slots (made by new: 1,300) holding 1,300 keys whose hashes are 7,919 i mod 2 * 2,213, collecting other keys whose hashes follow the receiver's slots: the same (x), backwards (4,425 - h, as x negated does), shifted (h + 1,000), doubled (2 h), every fifth replaced by one key (a sentinel), a plateau of 400 sentinels in the middle, and keeping 5 in 6 or 1 in 3 of them; for the Bags each element once or 3 times. Pharo's code adds them in the order of the receiver's slots to tables that its own slots sweep two times and more, which at this size makes clusters of tens of slots (up to 40,584 comparisons, 10 per value). The overrides, which measure the clusters every 256 slots (VMPrimitiveCollectionOverrides class>>#clusterOf:at:) and send no = to do so, compare keys at most as often as Pharo's code; their answers are equal to Pharo's and as large. testCollectedValuesDoNotCluster checks sizes where Pharo's code is quadratic"

	| counter keys mirror maps selections |
	self timeLimit: 120 seconds.
	counter := { 0 }.
	keys := (1 to: 1300) collect: [ :i | VMPrimitiveOverridesHashedKey hash: i * 7919 \\ (2 * 2213) counter: counter ].
	mirror := [ :hashBlock |
	          | map |
	          map := IdentityDictionary new.
	          keys do: [ :key | map at: key put: (VMPrimitiveOverridesHashedKey hash: (hashBlock value: key hash) counter: counter) ].
	          map ].
	maps := OrderedCollection new.
	maps
		add: 'same' -> nil;
		add: 'backwards' -> (mirror value: [ :h | 4425 - h ]);
		add: 'shifted' -> (mirror value: [ :h | h + 1000 ]);
		add: 'doubled' -> (mirror value: [ :h | 2 * h ]).
	(mirror value: [ :h | h ]) in: [ :same |
		| sentinel plateau seen |
		sentinel := VMPrimitiveOverridesHashedKey hash: 0 counter: counter.
		maps add: 'sentinel' -> (same collect: [ :each | each hash \\ 5 = 0 ifTrue: [ sentinel ] ifFalse: [ each ] ]).
		seen := 0.
		plateau := IdentityDictionary new.
		(Set new: 1300) addAll: keys; do: [ :key |
			seen := seen + 1.
			plateau at: key put: ((seen between: 451 and: 850) ifTrue: [ sentinel ] ifFalse: [ same at: key ]) ].
		maps add: 'plateau' -> plateau ].
	selections := { 'all' -> [ :x | true ]. '5 in 6' -> [ :x | x hash \\ 6 ~= 0 ]. '1 in 3' -> [ :x | x hash \\ 3 = 0 ] }.
	{ Set. Bag. #triple } do: [ :kind |
		| receiver built |
		counter at: 1 put: 0.
		receiver := (kind == Set ifTrue: [ Set ] ifFalse: [ Bag ]) new: keys size.
		keys do: [ :key | receiver add: key withOccurrences: (kind == #triple ifTrue: [ 3 ] ifFalse: [ 1 ]) ].
		built := counter first.
		self assert: (self snapshotOf: receiver) second equals: 2213.
		maps do: [ :map |
			| value operations |
			value := map value
				         ifNil: [ [ :x | x ] ]
				         ifNotNil: [ :m | [ :x | m at: x ] ].
			operations := kind == Set
				              ifTrue: [
					              selections flatCollect: [ :selection |
						              {
							              ('select:thenCollect: ' , selection key) -> [ receiver select: selection value thenCollect: value ].
							              ('reject:thenCollect: ' , selection key) -> [ receiver reject: [ :x | (selection value value: x) not ] thenCollect: value ] } ] ]
				              ifFalse: [ { 'collect:' -> [ receiver collect: value ] } ].
			operations do: [ :operation |
				| expected actual pharo ours |
				counter at: 1 put: 0.
				expected := self pharo: operation value.
				pharo := counter first.
				counter at: 1 put: 0.
				actual := self ours: operation value.
				ours := counter first.
				self assert: actual equals: expected.
				self assert: (self snapshotOf: actual) second equals: (self snapshotOf: expected) second.
				self
					assert: ours <= pharo
					description: kind printString , ' ' , operation key , ' ' , map key , ': ' , ours printString , ' comparisons, Pharo ' , pharo printString ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testBagsOfOtherContents [
	"A Bag given other contents than its class's (setContents:: an OrderedDictionary or a SmallDictionary, which have no Array; an IdentityDictionary in a Bag, whose equal keys the answer's Dictionary merges; a Dictionary in an IdentityBag) runs Pharo's collect: and select:, with the switch on as off: the same answers, as large as Pharo's"

	| equal |
	{ Bag -> OrderedDictionary. Bag -> SmallDictionary. Bag -> IdentityDictionary. IdentityBag -> Dictionary } do: [ :classes |
		| bag |
		bag := classes key new setContents: classes value new.
		1 to: 40 do: [ :i | bag add: i withOccurrences: i \\ 3 + 1 ].
		#( true false ) do: [ :on |
			VMPrimitiveCollectionOverrides active: on during: [
				self assert: (bag collect: [ :x | x \\ 7 ]) equals: (self pharo: [ bag collect: [ :x | x \\ 7 ] ]).
				self assert: (bag select: [ :x | x odd ]) equals: (self pharo: [ bag select: [ :x | x odd ] ]) ] ] ].
	"200 equal ByteStrings, not identical, in a Bag of IdentityDictionary contents: 200 keys, which the answer's contents merge into 1"
	equal := Bag new setContents: IdentityDictionary new.
	200 timesRepeat: [ equal add: 'a' copy ].
	{ [ equal select: [ :x | true ] ]. [ equal collect: [ :x | x ] ] } do: [ :block |
		| expected actual |
		expected := self pharo: block.
		actual := self ours: block.
		self assert: actual equals: expected.
		self assert: (self snapshotOf: actual) second equals: (self snapshotOf: expected) second ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testDifferential [
	"Every enumeration on every receiver, both ways: the same answers (or errors), the same arguments to the blocks in the same order, the receiver left as it was"

	| random choices |
	self timeLimit: 120 seconds.
	random := Random seed: 7.
	choices := {
		           [ :v | true ].
		           [ :v | false ].
		           [ :v | v hash even ].
		           [ :v | v isNil ] }.
	(self keySets: random) do: [ :keys |
		(self receiversOf: keys) do: [ :receiver |
			| before |
			before := self snapshotOf: receiver.
			(receiver isDictionary
				 ifTrue: [ self dictionaryOperations ]
				 ifFalse: [ self setOperations ]) do: [ :operation |
				choices do: [ :choice |
					| expected actual |
					expected := self pharo: [ self run: operation on: receiver choice: choice ].
					actual := self ours: [ self run: operation on: receiver choice: choice ].
					self assertRun: actual equals: expected for: operation receiver: receiver.
					self assert: (self snapshotOf: receiver) equals: before ] ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testErrors [
	"A block that fails: the same error, after the same calls, both ways"

	"50 elements: the failure among the first 64 selected; 200: past them (the selections gather the elements past the 64th, Dictionary>>#select:thenCollect: and #reject:thenCollect: past the 73rd)"
	#( 50 200 ) do: [ :n | (self simpleReceivers: n) do: [ :receiver |
		(receiver isDictionary
			 ifTrue: [ self dictionaryOperations ]
			 ifFalse: [ self setOperations ]) do: [ :operation |
			| failing expected actual |
			failing := [ :v |
			           (v isInteger and: [ v > (n * 3 // 4) ]) ifTrue: [ ZeroDivide new signal: 'at ' , v printString ].
			           true ].
			expected := self pharo: [ self run: operation on: receiver choice: failing ].
			actual := self ours: [ self run: operation on: receiver choice: failing ].
			operation key == #collect: ifFalse: [ self assert: expected first first identicalTo: #error ].
			self assertRun: actual equals: expected for: operation receiver: receiver ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testLoadDoits [
	"The doits of the baseline: collectionsSupportPreLoad and collectionsOverridesPreLoad set (define, the first time) the switch to #loading, before the overrides are compiled (the overrides then run Pharo's code), which VMPrimitiveCollectionOverrides class>>#initialize and collectionsSupportPostLoad leave alone; collectionsOverridesPostLoad, or overridesPostLoad when the overrides were not loaded again, set it from VMPrimitiveOverrides hidden; collectionsSupportPostLoad sets a switch that is not #loading (nil after unload) from it too. The global variable is never removed: the compiled overrides hold its binding"

	| baseline expected |
	baseline := BaselineOfVMPluginsPrimitives new.
	expected := VMPrimitiveOverrides hidden not.
	[
	baseline collectionsSupportPreLoad.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: #loading.
	self assert: ((Dictionary new at: 1 put: 2; yourself) collect: [ :v | v + 1 ]) equals: (Dictionary new at: 1 put: 3; yourself).
	self assert: (((1 to: 100) asSet select: [ :x | x odd ]) collect: [ :x | x ]) size equals: 50.
	VMPrimitiveCollectionOverrides initialize.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: #loading.
	baseline collectionsSupportPostLoad.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: #loading.
	baseline collectionsOverridesPreLoad.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: #loading.
	baseline collectionsOverridesPostLoad.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: expected.
	baseline collectionsSupportPreLoad.
	baseline overridesPostLoad.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: expected.
	VMPrimitiveCollectionOverrides unload.
	baseline collectionsSupportPostLoad.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: expected ] ensure: [
		VMPrimitiveCollectionOverrides hidden: VMPrimitiveOverrides hidden ]
]


{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testParkedEnumerationsSurviveTheUnload [
	"An enumeration parked in an override's loop (its block waits) while VM-Plugins-Primitives-Overrides-Collections-Support is unloaded (VMPrimitiveCollectionOverrides class>>#unload, the extension methods of the package removed) goes on to Pharo's answer: what it sends after the wait is on the class side of VMPrimitiveCollectionOverrides, whose obsolete class keeps it (Dictionary>>#select:thenCollect: and #reject:thenCollect: at their 73rd key put, Bag>>#select: and #collect:, Set>>#select:thenCollect:)"

	| support methods dictionary set bag blocks |
	support := PackageOrganizer default packageNamed: 'VM-Plugins-Primitives-Overrides-Collections-Support'.
	methods := support methods asArray reject: [ :each | each methodClass == VMPrimitiveCollectionOverrides class ].
	dictionary := Dictionary new.
	1 to: 200 do: [ :i | dictionary at: i put: i ].
	set := (1 to: 2000) asSet.
	bag := (1 to: 200) asBag.
	blocks := {
		          [ :wait | dictionary select: [ :v | wait value. true ] thenCollect: [ :v | v + 1 ] ].
		          [ :wait | dictionary reject: [ :v | wait value. false ] thenCollect: [ :v | v + 1 ] ].
		          [ :wait | bag select: [ :x | wait value. x odd ] ].
		          [ :wait | bag collect: [ :x | wait value. x \\ 70 ] ].
		          [ :wait | set select: [ :x | wait value. true ] thenCollect: [ :x | x ] ] }.
	blocks do: [ :block |
		| expected gate parked answer process |
		expected := self pharo: [ block value: [  ] ].
		gate := Semaphore new.
		parked := Semaphore new.
		process := [
		           | count |
		           count := 0.
		           answer := [
		                     self ours: [
			                     block value: [
				                     (count := count + 1) = 10 ifTrue: [
					                     parked signal.
					                     gate wait ] ] ] ]
			                     on: Error
			                     do: [ :error | error return: error ] ] forkAt: Processor activePriority + 1.
		parked wait.
		[
		VMPrimitiveCollectionOverrides unload.
		methods do: [ :each | each methodClass methodDict removeKey: each selector ifAbsent: [  ] ].
		gate signal.
		self waitUntil: [ process isTerminated ] ] ensure: [
			methods do: [ :each | each methodClass methodDict at: each selector put: each ].
			VMPrimitiveCollectionOverrides initialize ].
		self deny: (answer isKindOf: Error) description: answer printString.
		self assert: answer equals: expected ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> waitUntil: aBlock [

	| deadline |
	deadline := Time millisecondClockValue + 10000.
	[ aBlock value ] whileFalse: [
		Time millisecondClockValue > deadline ifTrue: [ ^ self fail: 'timed out' ].
		(Delay forMilliseconds: 2) wait ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testNonBoolean [
	"A selection block that answers what is not a Boolean: the same error both ways (reject: compares the answer with false, and collect: has no selection)"

	#( 20 200 ) do: [ :n | (self simpleReceivers: n) do: [ :receiver |
		(receiver isDictionary
			 ifTrue: [ self dictionaryOperations ]
			 ifFalse: [ self setOperations ]) do: [ :operation |
			| expected actual |
			expected := self pharo: [ self run: operation on: receiver choice: [ :v | nil ] ].
			actual := self ours: [ self run: operation on: receiver choice: [ :v | nil ] ].
			(#( #collect: #reject: ) includes: operation key) ifFalse: [
				self assert: actual first first identicalTo: #error ].
			self assertRun: actual equals: expected for: operation receiver: receiver ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testOverridesArePresent [

	self overrides do: [ :each | self assert: each package name equals: 'VM-Plugins-Primitives-Overrides-Collections' ].
	self assert: VMPrimitiveCollectionOverrides active identicalTo: VMPrimitiveOverrides hidden not
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testPackages [
	"The overrides and the methods they send are in VM-Plugins-Primitives-Overrides-Collections and -Collections-Support, which no older version of the baseline names, and send no selector of VM-Plugins-Primitives-Overrides or -Overrides-Support, which an older version replaces: loading one leaves them working. Set>>#select: and Bag>>#select: are not Pharo's: without them Collection>>#select: runs"

	| overrides helpers older sent |
	overrides := self overrides.
	helpers := (#( #presizedCollect: #presizedSelect: #presizedAssociationsSelect: #presizedSelect:thenCollect:from:to:into: #presizedReject:thenCollect:from:to:into: ) collect: [ :each | Dictionary >> each ])
	           , { (Set >> #presizedSelect:). (Set >> #presizedSelect:thenCollect:). (Set >> #presizedReject:thenCollect:). (Bag >> #presizedSelect:). (Bag >> #presizedCollect:). (Bag >> #presizeContentsToHold:). (Bag >> #presizableContents) }.
	helpers do: [ :each | self assert: each package name equals: 'VM-Plugins-Primitives-Overrides-Collections-Support' ].
	self assert: VMPrimitiveCollectionOverrides package name equals: 'VM-Plugins-Primitives-Overrides-Collections-Support'.
	"VMPrimitiveCollectionOverrides class>>#contentsOf: reads Bag's contents as its first instance variable"
	self assert: (Bag instVarIndexFor: #contents ifAbsent: [ 0 ]) equals: 1.
	self assert: (VMPrimitiveCollectionOverrides contentsOf: (Bag with: 3)) class identicalTo: Dictionary.
	self assert: ((VMPrimitiveCollectionOverrides contentsOf: (Bag with: 3)) at: 3) equals: 1.
	self assert: (Set superclass lookupSelector: #select:) identicalTo: Collection >> #select:.
	self assert: (Bag superclass lookupSelector: #select:) identicalTo: Collection >> #select:.
	self assert: (Set superclass lookupSelector: #select:thenCollect:) identicalTo: Collection >> #select:thenCollect:.
	self assert: (Set superclass lookupSelector: #reject:thenCollect:) identicalTo: Collection >> #reject:thenCollect:.
	self assert: (Bag superclass lookupSelector: #collect:) identicalTo: Collection >> #collect:.
	older := Set new.
	#( 'VM-Plugins-Primitives-Overrides' 'VM-Plugins-Primitives-Overrides-Support' ) do: [ :name |
		(PackageOrganizer default packageNamed: name) methods do: [ :each | older add: each selector ] ].
	overrides do: [ :each | self deny: (older includes: each selector) ].
	sent := Set new.
	(overrides , helpers) do: [ :each | sent addAll: each messages ].
	VMPrimitiveCollectionOverrides class methods do: [ :each | sent addAll: each messages ].
	self assert: (sent select: [ :each | older includes: each ]) asSet equals: #( #hidden #hidden: ) asSet.
	self assert: (VMPrimitiveCollectionOverrides class methods select: [ :each | each hasLiteral: (Smalltalk globals associationAt: #VMPrimitiveOverrides) ]) size equals: 1
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testReceiverChanged [
	"Blocks that add elements to the receiver while it is enumerated: the same answers, logs and receivers both ways, answers that find every element they hold (the buffers and the presized answers grow past the receiver's first size) and as large as Pharo's (200: past the 64th selected element, where Set>>#select: may gather an element twice once its block grew it)"

	#( 1 5 40 200 ) do: [ :n |
		{
			(Dictionary -> [ :d | d at: d size + 1000 put: d size ]).
			(IdentityDictionary -> [ :d | d at: d size + 1000 put: d size ]).
			(Set -> [ :s | s add: s size + 1000 ]).
			(IdentitySet -> [ :s | s add: s size + 1000 ]).
			(Bag -> [ :b | b add: b size + 1000 ]) } do: [ :change |
			| dictionary make operations |
			dictionary := change key includesBehavior: Dictionary.
			make := [
			        dictionary
				        ifTrue: [
					        | d |
					        d := change key new: n.
					        1 to: n do: [ :i | d at: i put: i ].
					        d ]
				        ifFalse: [ change key withAll: (1 to: n) ] ].
			operations := dictionary
				              ifTrue: [ self dictionaryOperations ]
				              ifFalse: [ self setOperations ].
			operations do: [ :operation |
				| run expected actual |
				run := [
				       | c |
				       c := make value.
				       {
					       (self run: operation on: c choice: [ :v |
						        c size < (n * 3) ifTrue: [ change value value: c ].
						        true ]).
					       c } ].
				expected := self pharo: run.
				actual := self ours: run.
				self assertRun: actual first equals: expected first for: operation receiver: nil.
				self assert: actual second equals: expected second.
				expected first first isCollection ifTrue: [
					self assert: (self snapshotOf: actual first first) second equals: (self snapshotOf: expected first first) second ] ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testReceiverGrownBySelect [
	"Set>>#select: whose block adds 100 elements to the receiver (250 elements) at its 135th evaluation, so that its array is replaced: the loop, as Set>>#do:, goes on in the new array from where it was and gathers some elements twice. The answer is Pharo's and as large (211 slots: it is filled as Pharo's code fills it, not grown for the gathered count first, which gave 463); with 2,000 elements added, the same"

	#( 100 2000 ) do: [ :added |
		| run expected actual |
		run := [
		       | s evaluations |
		       s := (1 to: 250) asSet.
		       evaluations := 0.
		       s select: [ :x |
			       (evaluations := evaluations + 1) = 135 ifTrue: [ 1001 to: 1000 + added do: [ :k | s add: k ] ].
			       x <= 250 ] ].
		expected := self pharo: run.
		actual := self ours: run.
		self assert: actual equals: expected.
		self assert: actual capacity equals: expected capacity ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testReceiverGrownBySelectThenCollect [
	"Dictionary>>#select:thenCollect: and #reject:thenCollect: (Dictionary and IdentityDictionary of 200 keys) whose select or reject block adds 200 keys to the receiver at its 80th evaluation (past the 73rd key put, where the rest of the loop runs in VMPrimitiveCollectionOverrides), so that its array is replaced: Pharo's loop reads the slots of the new array from where it was, up to the first array's size, and so does the rest of the override. The same answers and the same evaluations, both ways"

	{ Dictionary. IdentityDictionary } do: [ :class |
		#( #select:thenCollect: #reject:thenCollect: ) do: [ :selector |
			| run expected actual |
			run := [
			       | d evaluations log answer |
			       d := class new.
			       1 to: 200 do: [ :i | d at: i put: i ].
			       evaluations := 0.
			       log := OrderedCollection new.
			       answer := d
				                 perform: selector
				                 with: [ :v |
					                 log add: v.
					                 (evaluations := evaluations + 1) = 80 ifTrue: [ 1001 to: 1200 do: [ :k | d at: k put: k ] ].
					                 selector == #select:thenCollect: ]
				                 with: [ :v | v * 10 ].
			       { answer. log asArray } ].
			expected := self pharo: run.
			actual := self ours: run.
			self assert: actual second equals: expected second.
			self assert: actual first equals: expected first ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testSelectionsPast64Elements [
	"What the class comment of VMPrimitiveCollectionOverrides says of the selections past their 64th element, which send hash and = to the elements they gathered after every block has run: an error of hash of the 70th element selected comes after the block ran for all 200 elements (Pharo's code: after 70), the same error; a block that returns non-locally at its 80th evaluation leaves the method there, both ways; and Dictionary>>#collect: grows its answer for the receiver's size before the block runs. The answers are Pharo's otherwise"

	| probe receiver evaluations failing answers |
	probe := [ :i :block | VMPrimitiveOverridesHashProbe id: i onHash: block ].
	receiver := Set new.
	failing := OrderedCollection new.
	1 to: 200 do: [ :i | receiver add: (probe value: i value: [ :each | (failing includes: each) ifTrue: [ ZeroDivide new signal: 'hash' ] ]) ].
	answers := #( false true ) collect: [ :on |
		           | count |
		           evaluations := 0.
		           count := 0.
		           failing removeAll.
		           VMPrimitiveCollectionOverrides active: on during: [
			           [ receiver select: [ :each |
				             evaluations := evaluations + 1.
				             (count := count + 1) = 70 ifTrue: [ failing add: each ].
				             true ]. #answered ]
				           on: ZeroDivide
				           do: [ :error | error return: error class -> evaluations ] ] ].
	self assert: answers first equals: ZeroDivide -> 70.
	self assert: answers second equals: ZeroDivide -> 200.
	failing removeAll.
	answers := #( false true ) collect: [ :on |
		           evaluations := 0.
		           VMPrimitiveCollectionOverrides active: on during: [
			           [ :exit | receiver select: [ :each | (evaluations := evaluations + 1) = 80 ifTrue: [ exit value ]. true ] ] valueWithExit ].
		           evaluations ].
	self assert: answers equals: #( 80 80 ).
	"Dictionary>>#collect: whose block removes every other key: one key in the answer, both ways; the answer of the overrides was grown for 1,000"
	answers := #( false true ) collect: [ :on |
		           | d |
		           d := Dictionary new.
		           1 to: 1000 do: [ :i | d at: i put: i ].
		           VMPrimitiveCollectionOverrides active: on during: [
			           d collect: [ :v |
				           (d keys copyWithout: v) do: [ :k | d removeKey: k ifAbsent: [  ] ].
				           v ] ] ].
	self assert: answers first equals: answers second.
	self assert: answers first capacity equals: 5.
	self assert: answers second capacity equals: (self pharosCapacityFor: 1000 from: 5)
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testSubclasses [
	"Receivers of other classes run Pharo's code: their answers are Pharo's, slot for slot, and those of a PluggableDictionary and a PluggableSet keep their blocks (Set>>#select:thenCollect: and #reject:thenCollect: run Collection's code for a PluggableSet and a WeakSet)"

	| pluggable pluggableSet weak tree weakSet |
	pluggable := PluggableDictionary new.
	pluggable hashBlock: [ :key | key size ]; equalBlock: [ :a :b | a size = b size ].
	#( 'a' 'bb' 'ccc' 'dddd' ) do: [ :key | pluggable at: key put: key ].
	pluggableSet := PluggableSet new.
	pluggableSet hashBlock: [ :key | key size ]; equalBlock: [ :a :b | a size = b size ].
	pluggableSet addAll: #( 'a' 'bb' 'ccc' 'dddd' ).
	weak := WeakValueDictionary new.
	tree := KeyedTree new.
	weakSet := WeakSet new.
	1 to: 100 do: [ :i | weak at: i put: #( 1 2 3 ). tree at: i put: i ].
	weakSet addAll: #( #a #b #c #d #e ).
	{ pluggable. weak. tree. pluggableSet. weakSet } do: [ :receiver |
		| blocks |
		blocks := OrderedCollection new.
		blocks
			add: [ receiver select: [ :v | true ] ];
			add: [ receiver reject: [ :v | false ] ].
		blocks
			add: [ receiver select: [ :v | true ] thenCollect: [ :v | v ] ];
			add: [ receiver reject: [ :v | false ] thenCollect: [ :v | v ] ].
		receiver isDictionary ifTrue: [
			blocks
				add: [ receiver collect: [ :v | v ] ];
				add: [ receiver associationsSelect: [ :a | true ] ] ].
		blocks do: [ :block |
			| expected actual |
			expected := self pharo: block.
			actual := self ours: block.
			self assert: actual class identicalTo: expected class.
			self assert: (self snapshotOf: actual) equals: (self snapshotOf: expected) ] ].
	self assert: ((self ours: [ pluggable collect: [ :v | v ] ]) at: 'zz') equals: 'bb'.
	self assert: ((self ours: [ pluggableSet select: [ :v | true ] ]) includes: 'zz').
	self assert: ((self ours: [ pluggableSet select: [ :v | true ] thenCollect: [ :v | v ] ]) includes: 'zz').
	self assert: ((self ours: [ pluggableSet reject: [ :v | false ] thenCollect: [ :v | v ] ]) includes: 'zz')
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testSwitch [
	"VMPrimitiveOverrides hidden: sets the switch through VMPrimitiveCollectionOverrides class>>#hidden:"

	| saved |
	saved := VMPrimitiveOverrides hidden.
	[
	VMPrimitiveOverrides hidden: true.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: false.
	VMPrimitiveOverrides hidden: false.
	self assert: VMPrimitiveCollectionOverrides active identicalTo: true ] ensure: [ VMPrimitiveOverrides hidden: saved ]
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testTinyReceiversRunPharosCode [
	"Receivers of fewer than 4 keys (Dictionary, IdentityDictionary, Set, IdentitySet) or distinct elements (Bag, IdentityBag) run Pharo's code after one test of their size, without the test of their class: with the presized methods taken out of their classes, collect:, select:, reject:, select:thenCollect:, reject:thenCollect: and associationsSelect: of 0 to 3 keys still answer, as Pharo does, while 4 and 31 keys reach the presized method (Bag>>#collect: from 16 distinct elements on: 4 to 15 still answer); Dictionary>>#select:thenCollect: and #reject:thenCollect: of a Dictionary or an IdentityDictionary run Pharo's loop up to 73 keys, and from 74 keys on hand the rest of the loop to VMPrimitiveCollectionOverrides at their 73rd key put, not before (with the class-side methods taken out too: 72 keys put answer, 73 do not), where Pharo's answer would grow from 97 slots to 211. From 4 keys on, receivers of other classes pay the test of the class (the user's decision of 2026-12-06: VMPrimitiveCollectionOverrides). Set>>#select:, #select:thenCollect:, #reject:thenCollect:, Bag>>#select: and #collect: run Collection's code themselves, without a send to super"

	| presized receivers handOffs |
	handOffs := {
		            (VMPrimitiveCollectionOverrides class >> #select:thenCollect:of:from:to:into:).
		            (VMPrimitiveCollectionOverrides class >> #reject:thenCollect:of:from:to:into:) }.
	presized := {
		            (Dictionary >> #presizedCollect:).
		            (Dictionary >> #presizedSelect:).
		            (Dictionary >> #presizedAssociationsSelect:).
		            (Set >> #presizedSelect:).
		            (Set >> #presizedSelect:thenCollect:).
		            (Set >> #presizedReject:thenCollect:).
		            (Bag >> #presizedSelect:).
		            (Bag >> #presizedCollect:) }.
	receivers := [ :n |
	             {
		             ((1 to: n) inject: Dictionary new into: [ :d :i | d at: i put: i; yourself ]).
		             ((1 to: n) inject: IdentityDictionary new into: [ :d :i | d at: i put: i; yourself ]).
		             (1 to: n) asSet.
		             (1 to: n) asIdentitySet.
		             ((1 to: n) inject: Bag new into: [ :b :i | b add: i withOccurrences: 2; yourself ]).
		             ((1 to: n) inject: IdentityBag new into: [ :b :i | b add: i withOccurrences: 2; yourself ]) } ].
	{ (Set >> #select:). (Set >> #select:thenCollect:). (Set >> #reject:thenCollect:). (Bag >> #select:). (Bag >> #collect:) } do: [ :each | self deny: each sendsToSuper ].
	[
	presized do: [ :each | each methodClass methodDict removeKey: each selector ].
	self ours: [
		0 to: 3 do: [ :n |
			(receivers value: n) do: [ :receiver |
				| expected |
				expected := (receiver select: [ :x | x odd ]) size.
				self assert: expected equals: ((receiver isDictionary ifTrue: [ receiver values ] ifFalse: [ receiver asArray ]) count: [ :x | x odd ]).
				self assert: (receiver reject: [ :x | x odd ]) size equals: receiver size - expected.
				self assert: (receiver select: [ :x | x odd ] thenCollect: [ :x | x + 1 ]) size equals: expected.
				self assert: (receiver reject: [ :x | x odd ] thenCollect: [ :x | x + 1 ]) size equals: receiver size - expected.
				(receiver isDictionary or: [ receiver isKindOf: Bag ]) ifTrue: [
					self assert: (receiver collect: [ :x | x + 1 ]) size equals: receiver size ].
				receiver isDictionary ifTrue: [
					self assert: (receiver associationsSelect: [ :a | a value odd ]) size equals: expected ] ] ].
		#( 4 31 ) do: [ :n |
			(receivers value: n) do: [ :receiver | self should: [ receiver select: [ :x | x odd ] ] raise: MessageNotUnderstood ].
			((receivers value: n) allButFirst: 2) do: [ :receiver |
				(receiver isKindOf: Set) ifTrue: [
					self should: [ receiver select: [ :x | x odd ] thenCollect: [ :x | x ] ] raise: MessageNotUnderstood.
					self should: [ receiver reject: [ :x | x odd ] thenCollect: [ :x | x ] ] raise: MessageNotUnderstood ] ].
			self should: [ (receivers value: n) first collect: [ :x | x ] ] raise: MessageNotUnderstood.
			self should: [ (receivers value: n) first associationsSelect: [ :x | true ] ] raise: MessageNotUnderstood ].
		#( 4 15 ) do: [ :n | ((receivers value: n) last: 2) do: [ :receiver | self assert: (receiver collect: [ :x | x + 1 ]) size equals: receiver size ] ].
		((receivers value: 16) last: 2) do: [ :receiver | self should: [ receiver collect: [ :x | x ] ] raise: MessageNotUnderstood ].
		handOffs do: [ :each | each methodClass methodDict removeKey: each selector ].
		{ (Dictionary -> 73). (IdentityDictionary -> 73). (Dictionary -> 100). (IdentityDictionary -> 100) } do: [ :each |
			| receiver |
			receiver := (1 to: each value) inject: each key new into: [ :d :i | d at: i put: i; yourself ].
			self assert: (receiver select: [ :x | x <= 72 ] thenCollect: [ :x | x ]) size equals: 72.
			self assert: (receiver reject: [ :x | x > 72 ] thenCollect: [ :x | x ]) size equals: 72.
			each value = 73
				ifTrue: [
					self assert: (receiver select: [ :x | true ] thenCollect: [ :x | x ]) size equals: 73.
					self assert: (receiver reject: [ :x | false ] thenCollect: [ :x | x ]) size equals: 73 ]
				ifFalse: [
					self should: [ receiver select: [ :x | x <= 73 ] thenCollect: [ :x | x ] ] raise: MessageNotUnderstood.
					self should: [ receiver reject: [ :x | x > 73 ] thenCollect: [ :x | x ] ] raise: MessageNotUnderstood ] ].
		{ Dictionary. IdentityDictionary } do: [ :class |
			| receiver |
			receiver := (1 to: 74) inject: class new into: [ :d :i | d at: i put: i; yourself ].
			self should: [ receiver select: [ :x | true ] thenCollect: [ :x | x ] ] raise: MessageNotUnderstood.
			self should: [ receiver reject: [ :x | false ] thenCollect: [ :x | x ] ] raise: MessageNotUnderstood ] ] ] ensure: [
		presized do: [ :each | each methodClass methodDict at: each selector put: each ].
		handOffs do: [ :each | each methodClass methodDict at: each selector put: each ] ].
	self assert: (Dictionary includesSelector: #presizedCollect:)
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testWithoutItsSupport [
	"When VM-Plugins-Primitives-Overrides-Collections-Support is removed, Monticello sends VMPrimitiveCollectionOverrides class>>#unload, which sets the switch to nil: the overrides then run Pharo's code and send none of the methods of that package. Here unload is sent, then the methods are taken out of their classes: the enumerations work and answer Pharo's answers, slot for slot; initialize sets the switch again"

	| support methods dictionary set bag blocks expected actual |
	support := PackageOrganizer default packageNamed: 'VM-Plugins-Primitives-Overrides-Collections-Support'.
	dictionary := Dictionary new.
	1 to: 200 do: [ :i | dictionary at: i printString put: i ].
	set := (1 to: 200) asSet.
	bag := (1 to: 200) asBag.
	blocks := {
		          [ dictionary collect: [ :v | v + 1 ] ].
		          [ dictionary select: [ :v | v odd ] ].
		          [ dictionary reject: [ :v | v odd ] ].
		          [ dictionary associationsSelect: [ :a | a value odd ] ].
		          [ dictionary select: [ :v | v odd ] thenCollect: [ :v | v + 1 ] ].
		          [ dictionary reject: [ :v | v odd ] thenCollect: [ :v | v + 1 ] ].
		          [ set select: [ :x | x odd ] ].
		          [ set reject: [ :x | x odd ] ].
		          [ bag select: [ :x | x odd ] ].
		          [ bag reject: [ :x | x odd ] ].
		          [ set select: [ :x | x odd ] thenCollect: [ :x | x \\ 70 ] ].
		          [ set reject: [ :x | x odd ] thenCollect: [ :x | x + 1 ] ].
		          [ bag collect: [ :x | x \\ 70 ] ] }.
	expected := self pharo: [ blocks collect: [ :each | self snapshotOf: each value ] ].
	methods := support methods asArray reject: [ :each | each methodClass == VMPrimitiveCollectionOverrides class ].
	self assert: methods size >= 8.
	[
	VMPrimitiveCollectionOverrides unload.
	self assert: VMPrimitiveCollectionOverrides active equals: nil.
	methods do: [ :each | each methodClass methodDict removeKey: each selector ].
	self deny: (Dictionary includesSelector: #presizedCollect:).
	self deny: (Set includesSelector: #presizedSelect:).
	actual := blocks collect: [ :each | self snapshotOf: each value ] ] ensure: [
		methods do: [ :each | each methodClass methodDict at: each selector put: each ].
		VMPrimitiveCollectionOverrides initialize ].
	self assert: (actual collect: [ :each | each first collect: [ :a | a isAssociation ifTrue: [ a key -> a value ] ifFalse: [ a ] ] ]) equals: (expected collect: [ :each | each first collect: [ :a | a isAssociation ifTrue: [ a key -> a value ] ifFalse: [ a ] ] ]).
	self assert: (actual collect: #second) equals: (expected collect: #second).
	self assert: VMPrimitiveCollectionOverrides active identicalTo: VMPrimitiveOverrides hidden not.
	self assert: (Dictionary includesSelector: #presizedCollect:)
]

{ #category : 'data' }
VMPrimitiveOverridesCollectionTest >> overrides [
	"The methods of VM-Plugins-Primitives-Overrides-Collections: Pharo's methods of Dictionary it replaces, and the methods it adds to Set and Bag"

	^ (#( #collect: #select: #associationsSelect: #select:thenCollect: #reject:thenCollect: ) collect: [ :each | Dictionary >> each ])
	  , { (Set >> #select:). (Set >> #select:thenCollect:). (Set >> #reject:thenCollect:). (Bag >> #select:). (Bag >> #collect:) }
]

{ #category : 'helpers' }
VMPrimitiveOverridesCollectionTest >> pharosMethod: selector for: receiver [
	"Pharo's method that receiver runs for selector without the overrides, not installed: the source of Pharo's Dictionary method (Collections-Unordered, the same in Pharo 12 to 15, comments taken out) compiled for Dictionary, or Collection's method, which Set and Bag inherit in Pharo"

	| sources |
	receiver isDictionary ifFalse: [ ^ Collection >> selector ].
	sources := Dictionary new.
	sources
		at: #collect: put: 'collect: aBlock
	| newCollection |
	newCollection := self copyEmpty.
	self associationsDo:[:each |
		newCollection at: each key put: (aBlock value: each value).
	].
	^newCollection';
		at: #select: put: 'select: aBlock
	| newCollection |
	newCollection := self copyEmpty.
	self associationsDo: [ :each |
		(aBlock value: each value) ifTrue: [ newCollection add: each copy ] ].
	^ newCollection';
		at: #associationsSelect: put: 'associationsSelect: aBlock
	| newCollection |
	newCollection := self copyEmpty.
	self associationsDo:
		[:each |
		(aBlock value: each) ifTrue: [newCollection add: each]].
	^newCollection';
		at: #select:thenCollect: put: 'select: selectBlock thenCollect: collectBlock
	| newDictionary |
	tally = 0 ifTrue: [ ^ self copyEmpty ].
	newDictionary := self copyEmpty.
	1 to: array size do: [ :index |
		| assoc |
		assoc := array at: index.
		assoc ifNotNil: [
			(selectBlock value: assoc value) ifTrue: [
				newDictionary at: assoc key put: (collectBlock value: assoc value) ] ] ].
	^ newDictionary';
		at: #reject:thenCollect: put: 'reject: rejectBlock thenCollect: collectBlock
	| newDictionary |
	tally = 0 ifTrue: [ ^ self copyEmpty ].
	newDictionary := self copyEmpty.
	1 to: array size do: [ :index |
		| assoc |
		assoc := array at: index.
		assoc ifNotNil: [
			(rejectBlock value: assoc value) ifFalse: [
				newDictionary at: assoc key put: (collectBlock value: assoc value) ] ] ].
	^ newDictionary'.
	^ Dictionary compiler compile: (sources at: selector)
]

{ #category : 'tests' }
VMPrimitiveOverridesCollectionTest >> testPharosCodeInTheOverrides [
	"The overrides run a copy of Pharo's code for the receivers below their threshold (fewer than 4 keys; Bag>>#collect: 16 distinct elements; Dictionary>>#select:thenCollect: and #reject:thenCollect: 73 keys or fewer), for the other classes, and with the switch false: there the answer, its class, its capacity and the order of its slots, whether each association is the receiver's or a copy, and the arguments given to the blocks, in their order, the blocks of a pluggable answer, are those of Pharo's method itself (pharosMethod:for:, run with valueWithReceiver:arguments:), not of the overrides run the other way (testDifferential, testSubclasses), which run the same copies"

	| thresholds pluggable classes logged seen |
	thresholds := Dictionary new.
	#( #collect: #select: #associationsSelect: ) do: [ :each | thresholds at: Dictionary -> each put: 4 ].
	#( #select:thenCollect: #reject:thenCollect: ) do: [ :each | thresholds at: Dictionary -> each put: 74 ].
	#( #select: #select:thenCollect: #reject:thenCollect: ) do: [ :each | thresholds at: Set -> each put: 4 ].
	thresholds at: Bag -> #select: put: 4; at: Bag -> #collect: put: 16.
	pluggable := [ :class |
	             class new
		             hashBlock: [ :key | key hash ];
		             equalBlock: [ :a :b | a = b ];
		             yourself ].
	classes := {
		           ([ Dictionary new ] -> true).
		           ([ IdentityDictionary new ] -> true).
		           ([ pluggable value: PluggableDictionary ] -> false).
		           ([ WeakValueDictionary new ] -> false).
		           ([ Set new ] -> true).
		           ([ IdentitySet new ] -> true).
		           ([ pluggable value: PluggableSet ] -> false).
		           ([ Bag new ] -> true).
		           ([ IdentityBag new ] -> true) }.
	seen := Set new.
	logged := [ :log :block | [ :x | log add: x. block value: x ] ].
	#( 0 1 2 3 4 5 15 16 31 64 65 73 74 ) do: [ :n |
		classes do: [ :each |
			| receiver |
			receiver := each key value.
			1 to: n do: [ :i |
				receiver isDictionary
					ifTrue: [ receiver at: i put: i * 10 ]
					ifFalse: [ receiver add: i. (receiver isKindOf: Bag) ifTrue: [ receiver add: i ] ] ].
			(thresholds keys select: [ :key | (receiver class lookupSelector: key value) == (key key >> key value) ]) do: [ :key |
				| selector arguments |
				selector := key value.
				arguments := [ :log :choice |
				             selector numArgs = 1
					             ifTrue: [ { (logged value: log value: choice) } ]
					             ifFalse: [ {
							             (logged value: log value: choice).
							             [ :x | log add: #collect -> x. x + 1 ] } ] ].
				{ [ :x | true ]. [ :x | false ]. [ :x | (x isAssociation ifTrue: [ x value ] ifFalse: [ x ]) \\ 20 < 10 ] } do: [ :choice |
					#( true false ) do: [ :switch |
						(switch not or: [ each value not or: [ n < (thresholds at: key) ] ]) ifTrue: [
							| expectedLog expected actualLog actual |
							expectedLog := OrderedCollection new.
							expected := (self pharosMethod: selector for: receiver) valueWithReceiver: receiver arguments: (arguments value: expectedLog value: choice).
							actualLog := OrderedCollection new.
							actual := VMPrimitiveCollectionOverrides active: switch during: [
								          receiver perform: selector withArguments: (arguments value: actualLog value: choice) ].
							seen add: key.
							self assert: actualLog asArray equals: expectedLog asArray.
							self assertAnswer: actual equals: expected receiver: receiver.
							self assert: (self snapshotOf: actual) equals: (self snapshotOf: expected).
							(expected class includesBehavior: PluggableSet) | (expected class includesBehavior: PluggableDictionary) ifTrue: [
								#( 'hashBlock' 'equalBlock' ) do: [ :name |
									self assert: (actual instVarNamed: name) identicalTo: (expected instVarNamed: name) ] ] ] ] ] ] ] ].
	self assert: seen size equals: thresholds size
]
