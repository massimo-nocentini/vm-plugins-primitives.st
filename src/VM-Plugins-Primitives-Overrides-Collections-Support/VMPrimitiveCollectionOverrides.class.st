"
I hold the switch of the overrides of the enumerations of hashed collections that build a new one (`Dictionary>>#collect:`, `#select:`, `#associationsSelect:`, `#select:thenCollect:`, `#reject:thenCollect:`, and `Set>>#select:`, `#select:thenCollect:`, `#reject:thenCollect:`, `Bag>>#select:` and `#collect:`, which the package `VM-Plugins-Primitives-Overrides-Collections` adds; `reject:` sends `select:`), and the methods that gather their elements. The methods they send (`presizedCollect:`, `presizedSelect:`...) are in my package, `VM-Plugins-Primitives-Overrides-Collections-Support`, loaded before theirs.

Pharo's code starts the answer empty (`copyEmpty`, a table of 5 slots) and adds the elements in the order of the slots of the receiver, growing the table on the way. When the capacity of the receiver is close to a multiple of one of these intermediate capacities (Pharo's table of primes has 741,457 and 1,482,919 = 2 * 741,457 + 5) and the hashes are below 2^28, the elements of the first slots of the receiver have their homes in the first slots of the answer, twice as many as fit: linear probing makes one cluster that every later element walks to its end. A Dictionary of 1,000,000 SmallIntegers, ByteStrings or ByteSymbols takes 31 to 174 s for `collect:`, 0.2 to 0.8 s with the overrides. The overrides grow the answer once: Pharo's `copyEmpty`, grown at once (`presize:toHold:`) to the capacity that Pharo's code ends with, for the receiver's size in `collect:`, before it is filled; in the selections, the first 64 elements selected are added to it as Pharo's code adds them (tables of up to 97 slots, where a cluster costs nothing to speak of, and a selection of few elements costs what Pharo's does), the others are gathered in Arrays of 4,096 slots at most (young objects: an Array that doubled would be allocated in the old space and bring full garbage collections sooner; `chunks:with:`, `add:and:upTo:to:`), then added after the answer is grown to the capacity that all of them give it (`select:thenCollect:` and `reject:thenCollect:` keep Pharo's loop in the override itself and hand the rest to `presizedSelect:thenCollect:from:to:into:` and `presizedReject:thenCollect:from:to:into:` at the 64th key; the other selections write their loops out, without blocks of their own, which makes them faster than Pharo's code even when they select nothing). The answer is as large as Pharo's (for the enumerations that collect values, see below). In a table that does not grow, the total of the probes of linear probing does not depend on the order of the insertions: the answer costs what the receiver cost. Its elements are the same and in the same associations as Pharo's code makes them; the order in which the answer enumerates them may differ. Past the 64th element selected, the selections (`Dictionary>>#select:`, `#associationsSelect:`, `#select:thenCollect:`, `#reject:thenCollect:`, `Set>>#select:`, `Bag>>#select:`) send `hash` and `=` to the elements they gathered after every block has run, where Pharo's code sends them as each element is selected: an error of `hash` or `=` comes after the blocks ran for every element (Pharo's: when that element is added), a block that returns non-locally leaves fewer `hash` sends behind, and an element whose hash a later block evaluation changes is added under its new hash (Pharo's code added it under the old one, and its answer does not find it). `Dictionary>>#collect:` grows its answer for the receiver's size before the block runs: a block that removes keys of the receiver leaves an answer larger than Pharo's (Pharo's grows only for the keys it puts).

The enumerations that collect values into a Set or a Bag (`Set>>#select:thenCollect:` and `#reject:thenCollect:`, `Bag>>#collect:`) do not know how many of their values are distinct, and estimates of that number fail both ways (values that repeat only after many distinct ones, selections that keep most elements). They add their values to the answer as they come, as Pharo's code does (of two equal values, 1 and 1.0, the first is kept), and the answer grows as in Pharo's code; it ends with Pharo's capacity. The clusters come from values whose homes in the answer follow the order of the receiver's slots (the elements themselves, `x negated`, `x + k`, `x * 2`...: `SmallInteger>>#hash` is `hashMultiply`, linear modulo 2^28): Pharo's capacities double, so the receiver's is close to twice, four times... those the answer grows through, and once the slots read outnumber the answer's capacity, the values home a second time where the first ones are; a part of the answer filled beyond its slots by two sweeps holds one cluster that every later value walks. Rather than recognize such values (a rule on their hashes misses others: 679e4cf caught only those whose hashes advance as the slots do, not `x negated`), the overrides measure the clusters: every 256 slots of the receiver (256 values or more in a Bag) that added a value, in an answer of 512 slots or more, they walk the run of occupied slots from the home of the last value added (`clusterOf:at:`; only `hash` or `identityHash` is sent to the value; every 64 slots while the runs are longer than a quarter of that limit), and when it is longer than a sixteenth of the capacity, 256 slots at most (in tables up to 3/4 full whose values home at random, such runs were at most 117 slots long, in 741,457 slots), and the answer may still outgrow its capacity (`may:outgrow:`, from the receiver's elements left: otherwise its capacity is already Pharo's final one, and in a table that does not grow the probes do not depend on the order of the insertions), they grow it at once (`grow:`, as `HashedCollection>>#grow` would: the clusters of the smaller table are gone with it). An answer grown so is fitted at the end to the capacity that Pharo's code gives its size (`fit:from:`, one rehash): it is then as large as Pharo's. That rehash adds the values in the order of the larger table's slots, whose capacity is close to 2^k times the smaller's (the same chain of `HashTableSizes atLeast:`): k complete sweeps, which fill no part of it beyond what its size fills on the whole, three quarters at most. A cluster costs the probes to a bounded length before the answer grows, whatever the values; below some thousands of elements, where the clusters stay tens of slots long and few looks fall in them, the answer grows as Pharo's does.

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
VMPrimitiveCollectionOverrides class >> addUnsized: fullChunks and: chunk upTo: fill to: aHashedCollection [
	"aHashedCollection, after the elements gathered in fullChunks (nil, or an OrderedCollection of full Arrays) and in the fill first slots of chunk are added to it (add:), in the order they were gathered, as Pharo's code adds them, growing it on the way: for a gathering that may hold an element twice (Set>>#presizedSelect: of a receiver that its block grew), which add:and:upTo:to: would grow it for"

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
VMPrimitiveCollectionOverrides class >> clusterLimitOf: aHashedCollection [
	"The longest run of occupied slots that the enumerations that collect values let their answer keep before they grow it (clusterOf:at:): a sixteenth of its capacity, 256 slots at most. In tables up to three quarters full whose values home at random, the runs from the homes of the values added were at most 117 slots long (741,457 slots; 60 in 2,213)"

	^ aHashedCollection capacity // 16 min: 256
]

{ #category : 'presizing' }
VMPrimitiveCollectionOverrides class >> clusterOf: aHashedCollection at: anObject [
	"The length of the run of occupied slots of aHashedCollection (a Set, an IdentitySet, a Dictionary or an IdentityDictionary of 512 slots or more) from the home of anObject (its hash, or identity hash, modulo the capacity, as scanFor: takes it), up to clusterLimitOf: + 1: every value that homes in that run walks it. The enumerations that collect values look so at the last value they added, every 256 slots of the receiver, every 64 while the runs are longer than a quarter of that limit. Only hash or identityHash is sent to anObject, no ="

	| slots capacity class hash index run limit |
	slots := aHashedCollection array.
	capacity := slots size.
	class := aHashedCollection class.
	hash := (class == IdentitySet or: [ class == IdentityDictionary ])
		        ifTrue: [ anObject identityHash ]
		        ifFalse: [ anObject hash ].
	limit := capacity // 16 min: 256.
	index := hash \\ capacity + 1.
	run := 0.
	[ run <= limit and: [ (slots at: index) notNil ] ] whileTrue: [
		run := run + 1.
		index := index \\ capacity + 1 ].
	^ run
]

{ #category : 'presizing' }
VMPrimitiveCollectionOverrides class >> fit: aHashedCollection from: initialCapacity [
	"aHashedCollection, grown sooner than Pharo's code grows it (grow:), rehashed once (growTo:) to the capacity that Pharo's code gives it when its elements are added one by one to a table of initialCapacity (HashedCollection>>#fullCheck), when that is smaller"

	| capacity size |
	size := aHashedCollection size.
	capacity := initialCapacity.
	[ size > (capacity - (capacity // 4 max: 1)) ] whileTrue: [ capacity := HashTableSizes atLeast: capacity * 2 ].
	capacity < aHashedCollection capacity ifTrue: [ aHashedCollection growTo: capacity ].
	^ aHashedCollection
]

{ #category : 'presizing' }
VMPrimitiveCollectionOverrides class >> grow: aHashedCollection [
	"aHashedCollection grown at once (growTo:, one rehash) as HashedCollection>>#grow grows it, to HashTableSizes atLeast: twice its capacity: the enumerations that collect values (Set>>#presizedSelect:thenCollect:, #presizedReject:thenCollect:, Bag>>#presizedCollect:) grow their answer so, sooner than HashedCollection>>#fullCheck, when it clusters (clusterOf:at:)"

	aHashedCollection growTo: (HashTableSizes atLeast: aHashedCollection capacity * 2).
	^ aHashedCollection
]

{ #category : 'presizing' }
VMPrimitiveCollectionOverrides class >> may: aHashedCollection outgrow: count [
	"Whether aHashedCollection, given count more elements, may grow (HashedCollection>>#fullCheck). When it cannot, its capacity is Pharo's for its final size, and growing it sooner (grow:) only to fit it back at the end (fit:from:) would rebuild the same table: in a table that does not grow, the probes of linear probing do not depend on the order of the insertions"

	| capacity |
	capacity := aHashedCollection capacity.
	^ aHashedCollection size + count > (capacity - (capacity // 4 max: 1))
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
