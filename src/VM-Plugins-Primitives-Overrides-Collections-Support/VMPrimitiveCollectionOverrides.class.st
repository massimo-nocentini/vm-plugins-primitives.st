"
I hold the switch of the overrides of the enumerations of hashed collections that build a new one (`Dictionary>>#collect:`, `#select:`, `#associationsSelect:`, `#select:thenCollect:`, `#reject:thenCollect:`, and `Set>>#select:`, `#select:thenCollect:`, `#reject:thenCollect:`, `Bag>>#select:` and `#collect:`, which the package `VM-Plugins-Primitives-Overrides-Collections` adds; `reject:` sends `select:`), and the methods that gather their elements. The methods they send (`presizedCollect:`, `presizedSelect:`...) are in my package, `VM-Plugins-Primitives-Overrides-Collections-Support`, loaded before theirs.

Pharo's code starts the answer empty (`copyEmpty`, a table of 5 slots) and adds the elements in the order of the slots of the receiver, growing the table on the way. When the capacity of the receiver is close to a multiple of one of these intermediate capacities (Pharo's table of primes has 741,457 and 1,482,919 = 2 * 741,457 + 5) and the hashes are below 2^28, the elements of the first slots of the receiver have their homes in the first slots of the answer, twice as many as fit: linear probing makes one cluster that every later element walks to its end. A Dictionary of 1,000,000 SmallIntegers, ByteStrings or ByteSymbols takes 31 to 174 s for `collect:`, 0.2 to 0.8 s with the overrides. The overrides grow the answer once: Pharo's `copyEmpty`, grown at once (`presize:toHold:`) to the capacity that Pharo's code ends with, for the receiver's size in `collect:`, before it is filled; in the selections, the first 64 elements selected are added to it as Pharo's code adds them (tables of up to 97 slots, where a cluster costs nothing to speak of, and a selection of few elements costs what Pharo's does), the others are gathered in Arrays of 4,096 slots at most (young objects: an Array that doubled would be allocated in the old space and bring full garbage collections sooner; `chunks:with:`, `add:and:upTo:to:`), then added after the answer is grown to the capacity that all of them give it (`select:thenCollect:` and `reject:thenCollect:` keep Pharo's loop in the override itself and hand the rest to `select:thenCollect:of:from:to:into:` and `reject:thenCollect:of:from:to:into:` at their 73rd key put, the last one that Pharo's answer of 97 slots takes without growing to 211: handed over at the 64th, the selections of 65 to 73 keys gained no growth and cost 2 to 3 % more on Cog, 4 to 7 % in WebAssembly (agy w5 A1); the other selections write their loops out, without blocks of their own, which makes them faster than Pharo's code even when they select nothing). The answer is as large as Pharo's (for the enumerations that collect values, see below). In a table that does not grow, the total of the probes of linear probing does not depend on the order of the insertions: the answer costs what the receiver cost. Its elements are the same and in the same associations as Pharo's code makes them; the order in which the answer enumerates them may differ. Past the 64th element selected (the 73rd key put for `select:thenCollect:` and `reject:thenCollect:`), the selections (`Dictionary>>#select:`, `#associationsSelect:`, `#select:thenCollect:`, `#reject:thenCollect:`, `Set>>#select:`, `Bag>>#select:`) send `hash` and `=` to the elements they gathered after every block has run, where Pharo's code sends them as each element is selected: an error of `hash` or `=` comes after the blocks ran for every element (Pharo's: when that element is added), a block that returns non-locally leaves fewer `hash` sends behind, and an element whose hash a later block evaluation changes is added under its new hash (Pharo's code added it under the old one, and its answer does not find it). `Dictionary>>#collect:` grows its answer for the receiver's size before the block runs: a block that removes keys of the receiver leaves an answer larger than Pharo's (Pharo's grows only for the keys it puts).

The enumerations that collect values into a Set or a Bag (`Set>>#select:thenCollect:` and `#reject:thenCollect:`, `Bag>>#collect:`) do not know how many of their values are distinct, and estimates of that number fail both ways (values that repeat only after many distinct ones, selections that keep most elements). They add their values to the answer as they come, as Pharo's code does (of two equal values, 1 and 1.0, the first is kept), and the answer grows as in Pharo's code; it ends with Pharo's capacity. The clusters come from values whose homes in the answer follow the order of the receiver's slots (the elements themselves, `x negated`, `x + k`, `x * 2`...: `SmallInteger>>#hash` is `hashMultiply`, linear modulo 2^28): Pharo's capacities double, so the receiver's is close to twice, four times... those the answer grows through, and once the slots read outnumber the answer's capacity, the values home a second time where the first ones are; a part of the answer filled beyond its slots by two sweeps holds one cluster that every later value walks. Rather than recognize such values (a rule on their hashes misses others: 679e4cf caught only those whose hashes advance as the slots do, not `x negated`), the overrides measure the clusters: every 256 slots of the receiver (256 values or more in a Bag) that added a value, in an answer of 512 slots or more, they walk the run of occupied slots from the home of the last value added (`clusterOf:at:`; only `hash` or `identityHash` is sent to the value; every 64 slots while the runs are longer than a quarter of that limit), and when it is longer than a sixteenth of the capacity, 256 slots at most (in tables up to 3/4 full whose values home at random, such runs were at most 117 slots long, in 741,457 slots), and the answer may still outgrow its capacity (`may:outgrow:`, from the receiver's elements left: otherwise its capacity is already Pharo's final one, and in a table that does not grow the probes do not depend on the order of the insertions; the answer's size plus the elements left never grows while the receiver's slots stay the same Array, so once it cannot outgrow it the looks stop and the slots left are counted once more at most), they grow it at once (`grow:`, as `HashedCollection>>#grow` would: the clusters of the smaller table are gone with it). An answer grown so is fitted at the end to the capacity that Pharo's code gives its size (`fit:from:`, one rehash): it is then as large as Pharo's. That rehash adds the values in the order of the larger table's slots, whose capacity is close to 2^k times the smaller's (the same chain of `HashTableSizes atLeast:`): k complete sweeps, which fill no part of it beyond what its size fills on the whole, three quarters at most. A cluster costs the probes to a bounded length before the answer grows, whatever the values; below some thousands of elements, where the clusters stay tens of slots long and few looks fall in them, the answer grows as Pharo's does.

- The switch is the value of the global variable `VMPrimitiveCollectionOverridesActive`, which the overrides read without a message, after their tests of the size and of the class: true when `VMPrimitiveOverrides` is not hidden, false while `VMPrimitiveOverrides hidden: true` (which sets it through my `hidden:`), nil after I am removed from the system (my `unload`), `#loading` while the baseline loads my package or `VM-Plugins-Primitives-Overrides-Collections` (its preLoad doits send `loading`, which also defines it before the overrides are compiled; its postLoad doits `loaded`; my `initialize` leaves `#loading` alone). The overrides run Pharo's code unless it is true.
- Load the two packages with the baseline (Metacello). A load without its doits (MCVersionLoader, Iceberg's load of a package) compiles the overrides before my `initialize` defines the global variable, and Monticello's own enumerations of dictionaries of 4 keys or more then read it undeclared: the load stops on UndeclaredVariableRead (an Error in Pharo 12 to 15) and every such `Dictionary>>#collect:` fails until the variable exists. Such a load must define it first: `Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: nil` (Pharo's code until my `initialize`, at the end of the load, sets it), and must have loaded `VM-Plugins-Primitives-Overrides-Support` before (in an earlier load): my `initialize` asks `VMPrimitiveOverrides hidden`, and in one `MCVersionLoader` pass with that package it runs before the method is installed (MessageNotUnderstood). A switch read by a message (a class-side variable) does not help: Monticello installs the overrides before my class-side methods. Such loads are checked by scripts outside the image (vm-plugins-primitives.st's workflow scripts, `mcload*.st`), not by an SUnit test: a test that loads the packages again would replace the methods under test in the image that runs it.
- A baseline load that stops between its preLoad and postLoad doits (an error in a package) leaves the switch at `#loading`: Pharo's code runs until the packages are loaded again or `loaded` is sent.
- The overrides test the size of the receiver first (`tally`, `contents size` for a Bag): below 4 keys (distinct elements; 16 for `Bag>>#collect:`, 74 for `Dictionary>>#select:thenCollect:` and `#reject:thenCollect:`) a copy of Pharo's code follows the test at once, its answer in a temporary of its own, and returns; from there the class, then the switch, then Pharo's code again for the other classes (the class first: a receiver of another class leaves at its first comparisons without reading the switch, 0.5 to 1.5 % of a selection of no element of 4 to 32 keys, agy w5 round 2). The test is written `tally < 4 ifTrue: [ ... ^ answer ] ifFalse: [ (class and switch) ifTrue: [ ^ ... ] ifFalse: [ ... ^ newCollection ] ]`: the jump is fused with the comparison, and every branch returns, so that no receiver pushes and pops a nil (`ifFalse: [ ... ]` around the rest cost the small receivers a pushNil, a jumpTo and a pop, up to 2.5 % in the WebAssembly interpreter; statements `ifTrue: [ ... ^ answer ]` one after the other cost the receivers of 4 keys and more a pushNil and a pop each, 0.6 to 1.2 % of a selection of no element of 4 to 32 keys of the other classes in WebAssembly, agy w5 A3).
- The rule that an override is never more than 2 % slower than Pharo's code is waived for three kinds of receivers, by the user's decision of 2026-12-06 (the user chose the threshold of 4 keys over 4c26d05's 32, which ran Pharo's code below 32 keys for every class and gave up the presized code's speed-up there: 0.44 to 0.98 of Pharo's time for exact receivers of 4 to 31 keys). Measured in one Pharo 15 image against Pharo's methods compiled under other selectors (vm-plugins-primitives.st's workflow script `ab3.st`: 12 enumerations x 12 receiver kinds x 0, 1, 3, 4, 5, 10, 31, 32 and 100 keys, two launches, medians of rotated rounds; Cog 21 rounds of 20 ms, the WebAssembly interpreter in node 9 rounds of 200 ms):
  1. Receivers of other classes (PluggableDictionary, PluggableSet, WeakSet, the classes of users) of 4 to 31 keys (`Bag>>#collect:` 16 to 31), which pay the test of the class after the test of the size: median +0.6 % on Cog and +1.0 % in WebAssembly over 85 cells; at 4 keys -13.5 to +18 ns on Cog (up to +5.4 %, a selection of no element of a Dictionary subclass) and 38 to 156 ns in WebAssembly (+1.4 to +8.3 %, a selection of no element of a Set subclass). These numbers are those of e1137ec, before the nested test above, which takes 0.6 to 1.2 % off them in WebAssembly (Cog: no change). From 32 keys on they stay within 2 %.
  2. Empty receivers, which pay the test of the size: median +1.4 % on Cog (-2 to +7 ns, at most +4.0 %) and +2.3 % in WebAssembly (-1 to +20 ns, at most +5.4 %) over 50 cells.
  3. Receivers whose `tally` (Bag: `contents`) is nil, instances of subclasses made with `basicNew` and never initialized: not supported. They signal MessageNotUnderstood (`UndefinedObject>>#<`, `#<=`, `#size`) where Pharo's code might answer. A test for nil first was measured (agy u4 A1): +8.3 % on `Dictionary>>#collect:` of an empty receiver in the WebAssembly interpreter, +2.6 to 2.9 % for selections of no element; it is not made.
  Every other cell (receivers of 1 to 3 keys, exact receivers of 4 keys and more, other classes from 32 keys on) stays within 2 % of Pharo's time once the cells above 1 % were measured again with as many decoy cells (small Sets and Dictionaries of 1 to 3 keys in WebAssembly: medians of 8 launches +0.3 to +1.4 %).
- The methods that the overrides send while they may be parked in a loop (a block that waits) are on my class side (`select:thenCollect:of:from:to:into:`, `reject:thenCollect:of:from:to:into:`, `contentsOf:`, `elementsOf:from:`, `occurrencesOf:from:`, `occurrencesIn:from:`, `presizeContentsOf:toHold:`): when my package is unloaded under such a process, my obsolete class still holds them, where the extension methods are gone. Helpers are append-only: a released helper keeps its selector and its meaning (the instance-side `presizableContents`, `presizeContentsToHold:`, `presizedSelect:thenCollect:from:to:into:` and `presizedReject:thenCollect:from:to:into:` now answer through the class-side ones), so that a process parked in an earlier override still finds what it sends.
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
	"The switch, the value of the global variable VMPrimitiveCollectionOverridesActive, which the overrides read: true when they make their answers presized, that is when VMPrimitiveOverrides is not hidden; false when hidden; #loading while the baseline loads my package or VM-Plugins-Primitives-Overrides-Collections (loading, loaded); nil before I am initialized and after I am removed"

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


{ #category : 'helpers' }
VMPrimitiveCollectionOverrides class >> contentsOf: aBag [
	"The contents of aBag, the Dictionary of its distinct elements and their numbers of occurrences, Bag's first and only instance variable in Pharo 12 to 15 (VMPrimitiveOverridesCollectionTest>>#testPackages checks it): the overrides of Bag read it so after a loop that may have been parked (a class-side method, which a process parked while my package is unloaded still finds)"

	^ aBag instVarAt: 1
]

{ #category : 'helpers' }
VMPrimitiveCollectionOverrides class >> elementsOf: aSet from: start [
	"How many elements of aSet lie in its slots from start on (Set>>#presizedSelect:thenCollect: asks it when its answer clusters, rarely: it reads those slots)"

	| slots count |
	slots := aSet array.
	count := 0.
	start to: slots size do: [ :index | (slots at: index) ifNotNil: [ count := count + 1 ] ].
	^ count
]

{ #category : 'helpers' }
VMPrimitiveCollectionOverrides class >> occurrencesOf: aBag from: start [
	"How many occurrences of the elements of aBag lie in the slots of its contents from start on (kept for the processes parked in an earlier Bag>>#presizedCollect:, which now asks occurrencesIn:from: for the slots its loop reads)"

	| slots count |
	slots := (self contentsOf: aBag) array.
	count := 0.
	start to: slots size do: [ :index | (slots at: index) ifNotNil: [ :assoc | count := count + assoc value ] ].
	^ count
]

{ #category : 'helpers' }
VMPrimitiveCollectionOverrides class >> occurrencesIn: slots from: start [
	"How many occurrences lie in slots (the Array of the contents of a Bag, which Bag>>#presizedCollect:'s loop reads once) from start on (asked when its answer clusters, until the answer can no longer grow)"

	| count |
	count := 0.
	start to: slots size do: [ :index | (slots at: index) ifNotNil: [ :assoc | count := count + assoc value ] ].
	^ count
]

{ #category : 'helpers' }
VMPrimitiveCollectionOverrides class >> presizeContentsOf: aBag toHold: count [
	"The contents of aBag grown at once to the capacity that count distinct elements would grow them to (presize:toHold:), for Bag>>#presizedSelect:"

	^ self presize: (self contentsOf: aBag) toHold: count
]

{ #category : 'helpers' }
VMPrimitiveCollectionOverrides class >> reject: rejectBlock thenCollect: collectBlock of: aDictionary from: start to: limit into: newDictionary [
	"The rest of Dictionary>>#reject:thenCollect: (the override), from the slot start of aDictionary to limit (the size of the Array it had when the loop began, as Pharo's loop reads it once), once newDictionary holds 73 keys (Pharo's answer grows from 97 slots to 211 at its 74th), reading each slot from the Array that aDictionary has after the blocks ran for the slot before (a block that grows it replaces it, and Pharo's loop goes on in the new one): the associations that Pharo's at:put: would make (Association key:value:) gathered (in Arrays of 4,096 slots at most), then added to newDictionary after it is grown at once to the capacity they would grow it to. A class-side method, which a process parked in the override's loop while my package is unloaded still finds in my obsolete class"

	| slots full chunk fill |
	slots := aDictionary array.
	start to: limit do: [ :index |
		| assoc |
		assoc := slots at: index.
		assoc ifNotNil: [
			(rejectBlock value: assoc value) ifFalse: [
				(chunk isNil or: [ fill = chunk size ]) ifTrue: [
					chunk ifNotNil: [ full := self chunks: full with: chunk ].
					chunk := Array new: ((aDictionary size min: 4096) max: 16).
					fill := 0 ].
				chunk at: (fill := fill + 1) put: (Association key: assoc key value: (collectBlock value: assoc value)) ].
			"the blocks may have grown aDictionary, which replaces its Array: the next slot is read from the new one, as in Pharo's loop"
			slots := aDictionary array ] ].
	chunk ifNil: [ ^ newDictionary ].
	^ self add: full and: chunk upTo: fill to: newDictionary
]

{ #category : 'helpers' }
VMPrimitiveCollectionOverrides class >> select: selectBlock thenCollect: collectBlock of: aDictionary from: start to: limit into: newDictionary [
	"The rest of Dictionary>>#select:thenCollect: (the override), as reject:thenCollect:of:from:to:into: makes that of Dictionary>>#reject:thenCollect:"

	| slots full chunk fill |
	slots := aDictionary array.
	start to: limit do: [ :index |
		| assoc |
		assoc := slots at: index.
		assoc ifNotNil: [
			(selectBlock value: assoc value) ifTrue: [
				(chunk isNil or: [ fill = chunk size ]) ifTrue: [
					chunk ifNotNil: [ full := self chunks: full with: chunk ].
					chunk := Array new: ((aDictionary size min: 4096) max: 16).
					fill := 0 ].
				chunk at: (fill := fill + 1) put: (Association key: assoc key value: (collectBlock value: assoc value)) ].
			"the blocks may have grown aDictionary, which replaces its Array: the next slot is read from the new one, as in Pharo's loop"
			slots := aDictionary array ] ].
	chunk ifNil: [ ^ newDictionary ].
	^ self add: full and: chunk upTo: fill to: newDictionary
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
	"At the first load of my package, or of a version of it whose initialize changed: the switch from VMPrimitiveOverrides hidden, unless the baseline is loading (#loading: loaded sets it once VM-Plugins-Primitives-Overrides-Collections is loaded too)"

	self active == #loading ifFalse: [ self switchFromOverrides ]
]

{ #category : 'class initialization' }
VMPrimitiveCollectionOverrides class >> loaded [
	"Sent by the baseline's postLoad doits of VM-Plugins-Primitives-Overrides-Collections and of the whole load: when the switch is #loading (loading), set it from VMPrimitiveOverrides hidden"

	self active == #loading ifTrue: [ self switchFromOverrides ]
]

{ #category : 'class initialization' }
VMPrimitiveCollectionOverrides class >> loading [
	"Sent by the baseline's preLoad doits: the switch becomes #loading, which the overrides take for false (they run Pharo's code) and initialize leaves alone, until loaded, once both packages are loaded: Monticello installs the methods one by one, and a new override may send a helper that is not installed yet"

	Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: #loading
]

{ #category : 'class initialization' }
VMPrimitiveCollectionOverrides class >> switchFromOverrides [

	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'class initialization' }
VMPrimitiveCollectionOverrides class >> unload [
	"Sent when I am removed from the system (Class>>#removeFromSystem:, before the extension methods of my package are removed): the switch becomes nil, so that the overrides run Pharo's code and send none of the methods of my package, which are removed, then loaded again with me, before my initialize sets the switch"

	(Smalltalk globals includesKey: #VMPrimitiveCollectionOverridesActive) ifTrue: [
		Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: nil ]
]
