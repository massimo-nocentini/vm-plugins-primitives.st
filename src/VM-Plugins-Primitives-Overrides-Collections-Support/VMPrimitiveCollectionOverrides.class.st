"
I hold the switch of the overrides of the enumerations of hashed collections that build a new one (`Dictionary>>#collect:`, `#select:`, `#associationsSelect:`, `#select:thenCollect:`, `#reject:thenCollect:`, and `Set>>#select:`, `#select:thenCollect:`, `#reject:thenCollect:`, `Bag>>#select:` and `#collect:`, which the package `VM-Plugins-Primitives-Overrides-Collections` adds; `reject:` sends `select:`), and the methods that gather their elements. The methods they send (`presizedCollect:`, `presizedSelect:`...) are in my package, `VM-Plugins-Primitives-Overrides-Collections-Support`, loaded before theirs.

Pharo's code starts the answer empty (`copyEmpty`, a table of 5 slots) and adds the elements in the order of the slots of the receiver, growing the table on the way. When the capacity of the receiver is close to a multiple of one of these intermediate capacities (Pharo's table of primes has 741,457 and 1,482,919 = 2 * 741,457 + 5) and the hashes are below 2^28, the elements of the first slots of the receiver have their homes in the first slots of the answer, twice as many as fit: linear probing makes one cluster that every later element walks to its end. A Dictionary of 1,000,000 SmallIntegers, ByteStrings or ByteSymbols takes 31 to 174 s for `collect:`, 0.2 to 0.8 s with the overrides. The overrides grow the answer once: Pharo's `copyEmpty`, grown at once (`presize:toHold:`) to the capacity that Pharo's code ends with, for the receiver's size in `collect:`, before it is filled; in the selections, the first 64 elements selected are added to it as Pharo's code adds them (tables of up to 97 slots, where a cluster costs nothing to speak of, and a selection of few elements costs what Pharo's does), the others are gathered in Arrays of 4,096 slots at most (young objects: an Array that doubled would be allocated in the old space and bring full garbage collections sooner; `chunks:with:`, `add:and:upTo:to:`), then added after the answer is grown to the capacity that all of them give it (`select:thenCollect:` and `reject:thenCollect:` keep Pharo's loop in the override itself and hand the rest to `presizedSelect:thenCollect:from:to:into:` and `presizedReject:thenCollect:from:to:into:` at the 64th key; the other selections write their loops out, without blocks of their own, which makes them faster than Pharo's code even when they select nothing). The answer is as large as Pharo's (for the enumerations that collect values, see below). In a table that does not grow, the total of the probes of linear probing does not depend on the order of the insertions: the answer costs what the receiver cost. Its elements are the same and in the same associations as Pharo's code makes them; the order in which the answer enumerates them may differ.

The enumerations that collect values into a Set or a Bag (`Set>>#select:thenCollect:` and `#reject:thenCollect:`, `Bag>>#collect:`) do not know how many of their values are distinct. They add their values to the answer as they come, as Pharo's code does (of two equal values, 1 and 1.0, the first is kept), and look at the answer every 64 slots of the receiver (or every few values): while it holds fewer distinct values than 4 times the square root of the receiver's size, and at least 64, it grows as in Pharo's code (values of which few are distinct never leave such a table, and cost what Pharo's code costs; while the table grows, the clusters that Pharo's code may pile into it cost at most about 8 probes per element of the receiver). From there on the answer is grown at once for the distinct values to expect from the rest of the receiver, and a quarter more of those it does not hold yet (`grow:after:of:in:`, `expect:distinctOf:after:`: as many values as the slots read so far gave, in proportion, of which as many distinct as the coupon collector's estimate expects; values that were all distinct, those of a block that answers its argument, which cluster in Pharo's code, are expected all distinct), again when it is three fifths full (a Set), and it is shrunk once (`fit:from:`, one rehash) when it is still at least 8 times as large as Pharo's code leaves it, as soon as 4,096 values brought fewer new distinct ones than an eighth of them, or at the end: values all distinct at first, then repeated, are added faster to the smaller table, which fits in the caches. Otherwise the answer stays larger, by less than 8 times, as Pharo's own `Set>>#collect:` sizes its answer for the receiver's size: the rehash would cost about what Pharo's code spends growing the table.

- The switch is the value of the global variable `VMPrimitiveCollectionOverridesActive`, which the overrides read without a message: true when `VMPrimitiveOverrides` is not hidden, false while `VMPrimitiveOverrides hidden: true` (which sets it through my `hidden:`), nil after I am removed from the system (my `unload`). The overrides run Pharo's code unless it is true.
- They take their own way for the receivers of exactly the classes `Dictionary`, `IdentityDictionary`, `Set`, `IdentitySet`, `Bag` and `IdentityBag`, whose `species`, `copyEmpty`, `do:` and `associationsDo:` are Pharo's; every other receiver (`PluggableDictionary`, the weak collections, `MethodDictionary`, `SystemDictionary`, the classes of users...) runs Pharo's code.
- `active` answers the switch, `active:during:` sets it while a block runs (for the tests).

Neither package is in an older version of `BaselineOfVMPluginsPrimitives`, and none of their methods is in an older package: loading an older version over this one leaves them as they are. Unloading `VM-Plugins-Primitives-Overrides-Collections` removes `Dictionary>>#collect:`, `#select:`, `#associationsSelect:`, `#select:thenCollect:` and `#reject:thenCollect:`, which Pharo needs (Monticello does not put back the method an extension replaced); the methods it adds to `Set` and `Bag` are not Pharo's, and without them Pharo's inherited methods run.
"
Class {
	#name : 'VMPrimitiveCollectionOverrides',
	#superclass : 'Object',
	#category : 'VM-Plugins-Primitives-Overrides-Collections-Support',
	#package : 'VM-Plugins-Primitives-Overrides-Collections-Support'
}

{ #category : 'switch' }
VMPrimitiveCollectionOverrides class >> active [
	"The switch, the value of the global variable VMPrimitiveCollectionOverridesActive, which the overrides read: true when they make their answers presized, that is when VMPrimitiveOverrides is not hidden; false when hidden; nil before I am initialized and after I am removed"

	^ Smalltalk globals at: #VMPrimitiveCollectionOverridesActive ifAbsent: [ nil ]
]

{ #category : 'switch' }
VMPrimitiveCollectionOverrides class >> active: aBooleanOrNil during: aBlock [
	"The value of aBlock, run with the switch at aBooleanOrNil, then set back"

	| saved |
	saved := self active.
	Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: aBooleanOrNil.
	^ aBlock ensure: [ Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: saved ]
]

{ #category : 'buffers' }
VMPrimitiveCollectionOverrides class >> add: fullChunks and: chunk upTo: fill to: aHashedCollection [
	"aHashedCollection, after the elements gathered in fullChunks (nil, or an OrderedCollection of full Arrays) and in the fill first slots of chunk are added to it (add:), in the order they were gathered, once it is grown at once to the capacity that they and the elements it holds would grow it to"

	| count |
	count := fill.
	fullChunks ifNotNil: [ fullChunks do: [ :each | count := count + each size ] ].
	self presize: aHashedCollection toHold: aHashedCollection size + count.
	fullChunks ifNotNil: [ fullChunks do: [ :each | each do: [ :element | aHashedCollection add: element ] ] ].
	1 to: fill do: [ :index | aHashedCollection add: (chunk at: index) ].
	^ aHashedCollection
]

{ #category : 'buffers' }
VMPrimitiveCollectionOverrides class >> chunks: fullChunksOrNil with: aChunk [
	"The full chunks of a gathering, with aChunk after them. The gatherings keep their elements in Arrays of 4,096 slots at most, which the VM allocates in the young space: one Array that doubles would be allocated in the old space from 65,536 slots on, and the more an enumeration allocates there, the sooner a full garbage collection comes"

	^ (fullChunksOrNil ifNil: [ OrderedCollection new ])
		  addLast: aChunk;
		  yourself
]

{ #category : 'presizing' }
VMPrimitiveCollectionOverrides class >> grow: aHashedCollection after: drawn of: read in: slots [
	"aHashedCollection, to which drawn values were added one by one (or about as many elements were read), made from the first read of slots slots of a receiver, grown at once (presize:toHold:) for the distinct values to expect once the other slots are read, and a quarter more of those it does not hold yet: as many values as the first ones gave, in proportion, of which as many distinct as expect:distinctOf:after: expects (all of them, when the values so far were all distinct). A guess: a table that receives more grows again, as in Pharo's code"

	| total expected |
	total := drawn + (drawn * (slots - read) // (read max: 1)).
	expected := self expect: aHashedCollection size distinctOf: total after: drawn.
	^ self presize: aHashedCollection toHold: expected + (expected - aHashedCollection size // 4) + 1
]

{ #category : 'presizing' }
VMPrimitiveCollectionOverrides class >> presize: aHashedCollection toHold: count [
	"aHashedCollection, empty, grown at once to the capacity that adding count elements to it one by one gives it: HashedCollection>>#fullCheck grows a table of capacity c that holds more than c - (c // 4 max: 1) elements to HashTableSizes atLeast: c * 2 (HashedCollection>>#grow, Set>>#grow; the same in Pharo 12 to 15). Adding count elements then does not grow it, and it ends as large as Pharo's code leaves it (VMPrimitiveOverridesCollectionTest>>#testCapacities)"

	| capacity |
	capacity := aHashedCollection capacity.
	[ count > (capacity - (capacity // 4 max: 1)) ] whileTrue: [ capacity := HashTableSizes atLeast: capacity * 2 ].
	capacity = aHashedCollection capacity ifFalse: [ aHashedCollection growTo: capacity ].
	^ aHashedCollection
]

{ #category : 'presizing' }
VMPrimitiveCollectionOverrides class >> expect: distinct distinctOf: total after: drawn [
	"The number of distinct values to expect among total values, when the first drawn of them held distinct ones: drawn values drawn at random among d equally likely ones hold d * (1 - e ^ (drawn negated / d)) distinct ones on average (the coupon collector's), solved here for d by bisection, then the same for total. Values of which at least 8 in 9 were distinct are expected all distinct (total): those of a block that answers its argument, or one as distinct, which are the ones that cluster in Pharo's code (drawn may be an estimate, and the bisection, 20 steps with exp, cost 5 % of Set>>#select:thenCollect: of 100 SmallIntegers). A guess, which a table grown for it corrects on the way: when more come, it grows as in Pharo's code"

	| low high middle |
	drawn * 8 <= (distinct * 9) ifTrue: [ ^ total ].
	low := distinct asFloat.
	high := total asFloat * 64.0.
	high * (1.0 - (drawn negated / high) exp) < distinct ifTrue: [ ^ total ].
	20 timesRepeat: [
		middle := low + high / 2.0.
		middle * (1.0 - (drawn negated / middle) exp) < distinct
			ifTrue: [ low := middle ]
			ifFalse: [ high := middle ] ].
	^ ((high * (1.0 - (total negated / high) exp)) ceiling min: total) max: distinct
]

{ #category : 'presizing' }
VMPrimitiveCollectionOverrides class >> fit: aHashedCollection from: startCapacity [
	"aHashedCollection, grown for more distinct elements than it received (presize:toHold:, from startCapacity, one of the capacities that HashedCollection>>#grow goes through), shrunk once (HashedCollection>>#growTo:, one rehash) to the capacity that adding its elements one by one from startCapacity gives it (the first capacity from startCapacity on, as presize:toHold: steps, that holds its size), when few of them were distinct: when that capacity is at most an eighth of its own. Otherwise it is left as it is, at most 8 times as large as Pharo's code leaves it (Pharo's Set>>#collect: makes its answer for the receiver's size, whatever the number of distinct values): one rehash of its elements then costs about what Pharo's code spends growing the table for them, and would make the enumeration slower than Pharo's (Set>>#select:thenCollect: of 1,000 values of which 273 are distinct: 1.04 times Pharo's time with the rehash, 0.86 without)"

	| count capacity |
	count := aHashedCollection size.
	capacity := startCapacity.
	[ count > (capacity - (capacity // 4 max: 1)) ] whileTrue: [ capacity := HashTableSizes atLeast: capacity * 2 ].
	capacity * 8 <= aHashedCollection capacity ifTrue: [ aHashedCollection growTo: capacity ].
	^ aHashedCollection
]

{ #category : 'switch' }
VMPrimitiveCollectionOverrides class >> hidden: aBoolean [
	"true: the overrides run Pharo's code. Sent by VMPrimitiveOverrides class>>#hidden:"

	Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: aBoolean ~~ true
]

{ #category : 'class initialization' }
VMPrimitiveCollectionOverrides class >> initialize [

	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'class initialization' }
VMPrimitiveCollectionOverrides class >> unload [
	"Sent when I am removed from the system (Class>>#removeFromSystem:, before the extension methods of my package are removed): the switch becomes nil, so that the overrides run Pharo's code and send none of the methods of my package, which are removed, then loaded again with me, before my initialize sets the switch"

	(Smalltalk globals includesKey: #VMPrimitiveCollectionOverridesActive) ifTrue: [
		Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: nil ]
]
