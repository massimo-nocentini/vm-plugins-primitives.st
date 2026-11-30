"
I check the override of `RunArray>>#copyReplaceFrom:to:with:` (behind the appends, replacements, concatenations and attributes of Texts): on generated RunArrays and Texts, everything that can be seen of the answer and of the receiver is what Pharo's code gives, which the same override runs with `VMPrimitiveOverrides hidden: true`: the runs, the values (the same objects, slot by slot), the cache `lastIndex`, `lastRun`, `lastOffset` of the answer and of the receiver, and the errors.

The RunArrays have from 1 to 300 runs, of lengths 0 to 4, and values among equal objects that are not the same (empty Arrays, Arrays of attributes, 1 and 1.0, nil); their cache is empty, loaded by `at:` of an index from -1 to the size + 2 (also beyond the size + 1, where `at:setRunOffsetAndValue:` answers past the last run), or one that does not hold (as `coalesce` leaves it); some have runs that are negative, Floats, Fractions, LargeIntegers, nil or Points (`testOddRuns` puts one at each place, with indexes around it and from 1). The replacements are RunArrays of 0 to 5 runs (with zero or Float runs), the receiver itself, or an Array; `testEdges` adds receivers without runs, replacements whose values are fewer or more than their runs, caches that do not hold at lastIndex 0 to 4 (the bounds up to which Pharo's first `at:setRunOffsetAndValue:` uses the cache: 1 for start > 1, stop + 1 for start = 1), and an empty replacement whose cache is set (`removeAll` keeps it), which a whole copy must not copy. The indexes go from -1 to the size + 3, `stop` from `start - 3` on, and some are Floats or nil. Every answer is also checked to be neither the receiver nor the replacement, and to hold none of their Arrays (`sharing:with:`), as Pharo's.

The comparisons sent to the values, and the receiver's cache at each, are checked by `testComparisons`, with values that record them (`VMPrimitiveOverridesLoggedValue`), also when an addition of runs fails (`testErrorsInMerges`), and when such a value's `=` changes the receiver through RunArray's own messages, during the first or the second comparison (`testChangedDuringComparison`), or writes one slot of its cache (`testCacheWrittenDuringComparison`); a read-only receiver signals as many `ModificationForbidden` (`testReadOnly`).

Every test runs with the switch at 0 (`performTest`): the override makes the copy from 1 run, as on Cog, also on the WebAssembly VM, whose own minimum (`VMPrimitiveTextOverrides class>>#runsMinimumOfThisVM`) is checked by `testMinimum`, with random cases under minimums of 100 and 1,000; `testFastPathTaken` checks, with a method that counts its calls in the place of the helper, that the override reaches the helper from that number of runs on, and not below it. `testPackages` and `testWithoutItsSupport` check that the override sends nothing that an older version of the baseline would remove, and that `VMPrimitiveTextOverrides class>>#unload`, which Monticello sends when `-Text-Support` is removed, sets the switch to `runsHidden` (`SmallInteger maxVal`); `testMinimum` also checks that the baseline's `textOverridesPreLoad` makes a nil switch a SmallInteger, before the override is loaded, and that `textSupportPreLoad` and `textSupportPostLoad` hold Pharo's code while `-Text-Support` is loaded over a version of it, then set the switch back.

`testTextSequences` applies the same random sequence of operations to two Texts, one with Pharo's code: `replaceFrom:to:with:`, `nextPutAll:` of a WriteStream and of a TextStream, `addAttribute:from:to:`, `removeAttribute:from:to:`, `copyReplaceFrom:to:with:`, `,`, `reversed`, `copyFrom:to:`, `append:`, `prepend:`, `at:put:` and `mapValues:` and `coalesce` of the runs; after each, the strings, the runs, the attributes, the caches, the answers, `printString` and `asString` must agree. `testMicrodown` renders a document both ways.
"
Class {
	#name : 'VMPrimitiveOverridesRunArrayTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool',
		'attributes'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> assert: snapshot sameAs: other [
	"Snapshots of the same objects: equal, and the values of the runs the same objects"

	self assertSame: snapshot as: other
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> assertSame: a as: b [
	"Equal, and for snapshots of RunArrays the values the same objects, or Arrays of the same objects (the Arrays of attributes that Text makes)"

	(a isArray and: [ a notEmpty and: [ a first == #runArray ] ])
		ifTrue: [
			self assert: (b isArray and: [ b size = 4 and: [ b first == #runArray ] ]).
			self assert: a second equals: b second.
			self assert: (a at: 4) equals: (b at: 4).
			self assert: a third size equals: b third size.
			a third with: b third do: [ :x :y | self assert: (self value: x sameAs: y) ] ]
		ifFalse: [
			(a isArray and: [ b isArray and: [ a size = b size ] ])
				ifTrue: [ a with: b do: [ :x :y | self assertSame: x as: y ] ]
				ifFalse: [ self assert: a equals: b ] ]
]

{ #category : 'data' }
VMPrimitiveOverridesRunArrayTest >> attributes [

	^ attributes ifNil: [ attributes := {
		  TextEmphasis bold.
		  TextEmphasis italic.
		  TextEmphasis underlined.
		  (TextColor color: Color red).
		  (TextColor color: Color red).
		  TextEmphasis normal } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> outcome: aBlock [
	"A snapshot of the answer of aBlock, or { #error. the class of the error. its messageText }"

	^ [ self snapshot: aBlock value ]
		  on: Error
		  do: [ :error | {
				  #error.
				  error class.
				  error messageText } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> pharo: aBlock [
	"The value of aBlock run by Pharo's code (VMPrimitiveOverrides hidden: true), the switch of the override set back afterwards to what it was"

	^ VMPrimitiveTextOverrides runsMinimum: VMPrimitiveTextOverrides runsMinimum during: [
		  VMPrimitiveOverrides hidden: true.
		  aBlock ensure: [ VMPrimitiveOverrides hidden: false ] ]
]

{ #category : 'running' }
VMPrimitiveOverridesRunArrayTest >> performTest [
	"With the switch at 0: the override makes the copy from 1 run, on every VM"

	VMPrimitiveTextOverrides runsMinimum: 0 during: [ super performTest ]
]

{ #category : 'data' }
VMPrimitiveOverridesRunArrayTest >> randomIndex: random size: size [
	"Mostly in 1 to size + 1, sometimes around it, rarely not a SmallInteger"

	| roll |
	roll := random nextInteger: 100.
	roll = 1 ifTrue: [ ^ nil ].
	roll = 2 ifTrue: [ ^ 2.0 ].
	roll <= 8 ifTrue: [ ^ (random nextInteger: 5) - 2 ].
	roll <= 14 ifTrue: [ ^ size + (random nextInteger: 4) - 1 ].
	^ random nextInteger: size + 1
]

{ #category : 'data' }
VMPrimitiveOverridesRunArrayTest >> randomRunArray: random runs: count [
	"A RunArray of count runs, its cache in one of the states listed in my comment, and the values it can take"

	| pool runs values array size roll |
	pool := self valuePool.
	runs := Array new: count.
	values := Array new: count.
	1 to: count do: [ :index |
		runs at: index put: ((random nextInteger: 10) = 1
				 ifTrue: [ 0 ]
				 ifFalse: [ random nextInteger: 4 ]).
		values at: index put: (pool at: (random nextInteger: pool size)) ].
	(random nextInteger: 25) = 1 ifTrue: [
		runs at: (random nextInteger: count) put: (#( -1 -3 2.0 0.5 nil #point #large #fraction ) at: (random nextInteger: 8)).
		(runs includes: #point) ifTrue: [ runs at: (runs indexOf: #point) put: 1 @ 2 ].
		(runs includes: #large) ifTrue: [ runs at: (runs indexOf: #large) put: (2 raisedTo: 64) ].
		(runs includes: #fraction) ifTrue: [
			runs at: (runs indexOf: #fraction) put: 1 / 2.
			count > 1 ifTrue: [ runs at: (runs indexOf: 1 / 2) \\ count + 1 put: 3 / 2 ] ] ].
	array := RunArray runs: runs values: values.
	size := self sizeOf: array runs: count.
	roll := random nextInteger: 10.
	roll <= 4 ifTrue: [ [ array at: (self randomIndex: random size: size) ] on: Error do: [ :error | ] ].
	roll = 5 ifTrue: [
		array instVarNamed: #lastIndex put: (random nextInteger: 3) - 1.
		array instVarNamed: #lastRun put: (random nextInteger: count + 1).
		array instVarNamed: #lastOffset put: (random nextInteger: 4) - 2 ].
	roll = 6 ifTrue: [
		array instVarNamed: #lastIndex put: (random nextInteger: size + 2).
		array instVarNamed: #lastRun put: (random nextInteger: count).
		array instVarNamed: #lastOffset put: (random nextInteger: 3) - 1 ].
	^ array
]

{ #category : 'data' }
VMPrimitiveOverridesRunArrayTest >> randomText: random [
	"A Text of up to 12 characters, with attributes on some of them"

	| text size |
	size := random nextInteger: 12.
	text := ((String new: size) collect: [ :each | 'abcd ' at: (random nextInteger: 5) ]) asText.
	(random nextInteger: 4) timesRepeat: [
		| start |
		start := random nextInteger: size.
		text addAttribute: (self attributes at: (random nextInteger: self attributes size)) from: start to: (start + (random nextInteger: 4) min: size) ].
	^ text
]

{ #category : 'data' }
VMPrimitiveOverridesRunArrayTest >> sizeOf: aRunArray runs: count [
	"The size of aRunArray when it is a SmallInteger not below 0, else count (for the indexes of a RunArray whose runs are not all such)"

	| size |
	size := [ aRunArray size ] on: Error do: [ :error | count ].
	^ (size isInteger and: [ size >= 0 ])
		  ifTrue: [ size ]
		  ifFalse: [ count ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> snapshot: anObject [
	"What can be seen of anObject: of a RunArray its runs, its values and its cache; of a Text its string and the snapshot of its runs; else the object itself"

	(anObject isKindOf: RunArray) ifTrue: [
		^ {
			  #runArray.
			  anObject runs copy.
			  anObject values copy.
			  {
				  (anObject instVarNamed: #lastIndex).
				  (anObject instVarNamed: #lastRun).
				  (anObject instVarNamed: #lastOffset) } } ].
	anObject isText ifTrue: [
		^ {
			  anObject string copy.
			  (self snapshot: anObject runs) } ].
	^ anObject
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testCopyReplace [
	"Random receivers, replacements and indexes: answer, receiver and replacement as with Pharo's code"

	| random |
	random := Random seed: 20261129.
	3000 timesRepeat: [
		| seed count |
		seed := random nextInteger: 1000000000.
		count := (random nextInteger: 6) = 1
			         ifTrue: [ 100 + (random nextInteger: 200) ]
			         ifFalse: [ random nextInteger: 30 ].
		self assertCopyReplaceSeed: seed runs: count ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> assertCopyReplaceSeed: seed runs: count [
	"Make the same receiver, replacement and indexes twice from seed, and compare everything after copyReplaceFrom:to:with: with Pharo's code"

	| make pharo fast |
	make := [
	        | random receiver replacement size start stop roll |
	        random := Random seed: seed.
	        receiver := self randomRunArray: random runs: count.
	        size := self sizeOf: receiver runs: count.
	        roll := random nextInteger: 20.
	        replacement := roll = 1
		                       ifTrue: [ receiver ]
		                       ifFalse: [
			                       roll = 2
				                       ifTrue: [ Array with: #() with: #() ]
				                       ifFalse: [
					                       roll <= 4
						                       ifTrue: [ RunArray new ]
						                       ifFalse: [ self randomRunArray: random runs: (random nextInteger: 5) ] ] ].
	        start := self randomIndex: random size: size.
	        stop := (start isInteger and: [ (random nextInteger: 10) > 1 ])
		                ifTrue: [ start - 1 + (random nextInteger: (size + 3 - start max: 1)) - (random nextInteger: 3) + 1 ]
		                ifFalse: [ self randomIndex: random size: size ].
	        {
		        receiver.
		        replacement.
		        start.
		        stop } ].
	pharo := self pharo: [ self runCopyReplace: make value ].
	fast := self runCopyReplace: make value.
	self assert: fast sameAs: pharo
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> runCopyReplace: inputs [
	"The outcome of copyReplaceFrom:to:with: of inputs { receiver. replacement. start. stop }, then the snapshots of the receiver and the replacement, and what the answer shares with them (sharing:with:)"

	| answer outcome |
	outcome := self outcome: [ answer := inputs first copyReplaceFrom: (inputs at: 3) to: (inputs at: 4) with: inputs second ].
	^ {
		  outcome.
		  (self snapshot: inputs first).
		  (self snapshot: inputs second).
		  (inputs third) printString.
		  (inputs at: 4) printString.
		  (self sharing: answer with: inputs) }
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> sharing: answer with: inputs [
	"Whether answer is the receiver or the replacement of inputs, and, for a RunArray, whether its runs or values Array is one of theirs: Pharo's code always answers a new RunArray with new Arrays"

	| others |
	others := { inputs first. inputs second }.
	^ (others collect: [ :each | answer == each ]) , ((answer isKindOf: RunArray)
		   ifTrue: [
			   others
				   inject: #()
				   into: [ :all :each |
					   all , ((each isKindOf: RunArray)
						    ifTrue: [ {
								    (answer runs == each runs).
								    (answer values == each values).
								    (answer runs == each values).
								    (answer values == each runs) } ]
						    ifFalse: [ #() ]) ] ]
		   ifFalse: [ #() ])
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testEdges [
	"Hand-made cases: appends at the end, the whole receiver, empty replacements, zero runs at both ends, equal values that merge across both joins, a cache that holds and one that does not"

	| cases |
	cases := OrderedCollection new.
	cases add: [ { (RunArray runs: #( 3 2 ) values: #( #a #b )). (RunArray runs: #( 1 ) values: #( #b )). 6. 5 } ].
	cases add: [ { (RunArray runs: #( 3 2 ) values: #( #a #b )). (RunArray runs: #( 1 ) values: #( #c )). 6. 5 } ].
	cases add: [ { (RunArray runs: #( 3 2 ) values: #( #a #b )). (RunArray runs: #( 2 ) values: #( #a )). 1. 5 } ].
	cases add: [ { (RunArray runs: #( 3 2 ) values: #( #a #b )). (RunArray runs: #( 2 ) values: #( #a )). 1. 4 } ].
	cases add: [ { (RunArray runs: #( 3 2 ) values: #( #a #b )). RunArray new. 2. 4 } ].
	cases add: [ { (RunArray runs: #( 3 2 ) values: #( #a #b )). RunArray new. 1. 0 } ].
	cases add: [ { (RunArray runs: #( 0 3 0 2 0 ) values: #( #z #a #y #b #x )). (RunArray runs: #( 1 ) values: #( #a )). 2. 3 } ].
	cases add: [ { (RunArray runs: #( 0 3 0 2 0 ) values: #( #z #a #y #b #x )). (RunArray runs: #( 1 0 ) values: #( #a #b )). 4. 3 } ].
	cases add: [ { (RunArray runs: #( 2 2 2 ) values: #( #a #b #a )). (RunArray runs: #( 1 ) values: #( #a )). 3. 4 } ].
	cases add: [ { (RunArray runs: #( 2 2 2 ) values: #( #a #b #a )). (RunArray runs: #( 1 2 ) values: #( #a #a )). 3. 4 } ].
	cases add: [ { (RunArray runs: #( 2 2 2 ) values: #( #a #b #a )). (RunArray runs: #( 1.5 ) values: #( #a )). 3. 4 } ].
	cases add: [ { (RunArray runs: #( 5 ) values: #( #a )). (RunArray runs: #( 1 ) values: #( #a )). 6. 5 } ].
	cases add: [ { (RunArray runs: #( 5 ) values: #( #a )). (RunArray runs: #( 1 ) values: #( #a )). 7. 6 } ].
	cases add: [ { (RunArray runs: #( 5 ) values: #( #a )). (RunArray runs: #( 1 ) values: #( #a )). 0. 2 } ].
	cases add: [ { (RunArray new: 0). (RunArray runs: #( 1 ) values: #( #a )). 1. 0 } ].
	cases add: [
		| array |
		array := RunArray runs: #( 2 3 4 ) copy values: #( #a #b #c ) copy.
		array at: 5.
		{ array. (RunArray runs: #( 1 ) values: #( #d )). 4. 6 } ].
	cases add: [
		| array |
		array := RunArray runs: #( 2 3 4 ) copy values: #( #a #b #c ) copy.
		array at: 1.
		{ array. (RunArray runs: #( 1 ) values: #( #d )). 1. 3 } ].
	cases add: [
		| array |
		array := RunArray runs: #( 2 3 4 ) copy values: #( #a #b #c ) copy.
		array at: 0.
		{ array. (RunArray runs: #( 1 ) values: #( #d )). 2. 3 } ].
	cases add: [
		| array |
		array := RunArray runs: #( 2 3 4 ) copy values: #( #a #b #c ) copy.
		array at: 2.
		array runs at: 1 put: 4.
		{ array. (RunArray runs: #( 1 ) values: #( #d )). 1. 3 } ].
	cases add: [
		| array |
		array := RunArray runs: #( 2 2 2 ) copy values: #( #a #b #b ) copy.
		array at: 1.
		array replace: [ :each | #a ].
		{ array. (RunArray runs: #( 1 ) values: #( #d )). 1. 2 } ].
	"whole copies (start = 1, stop at least the size): a copy of the replacement, its cache included"
	cases add: [
		| replacement |
		replacement := RunArray runs: #( 2 1 ) copy values: #( #a #b ) copy.
		replacement at: 3.
		{ (RunArray runs: #( 3 2 ) values: #( #a #b )). replacement. 1. 5 } ].
	cases add: [
		| replacement |
		replacement := RunArray runs: #( 2 1 ) copy values: #( #a #b ) copy.
		replacement at: 2.
		{ (RunArray runs: ((1 to: 12) collect: [ :index | index \\ 3 ]) values: ((1 to: 12) collect: [ :index | index ])). replacement. 1. 40 } ].
	cases add: [ { (RunArray runs: #( 0 0 ) values: #( #a #b )). (RunArray runs: #( 1 ) values: #( #c )). 1. 0 } ].
	cases add: [ { (RunArray runs: #( 3 2 ) values: #( #a #b )). (RunArray runs: #( 1 ) values: #( #c )). 1. 4 } ].
	cases add: [ { (RunArray runs: #( 3 -2 ) values: #( #a #b )). (RunArray runs: #( 1 ) values: #( #c )). 1. 4 } ].
	cases add: [ { (RunArray runs: #( 3 2 ) values: #( #a #b )). (RunArray runs: { nil } values: #( #c )). 1. 5 } ].
	"no runs: start = 1 is the whole copy (Pharo's size sends nothing then); other starts fail"
	#( #( 1 0 ) #( 1 1 ) #( 1 7 ) #( 2 1 ) #( 2 3 ) ) do: [ :indexes |
		{ RunArray new. (RunArray runs: #( 1 ) values: #( #c )). (RunArray runs: #( 2 0 ) values: #( #c #d )) } do: [ :replacement |
			cases add: [ { RunArray new. replacement copy. indexes first. indexes second } ].
			cases add: [ { (RunArray runs: #() values: #( #a )). replacement copy. indexes first. indexes second } ] ] ].
	"replacements whose values are fewer or more than their runs, everywhere: Pharo's code reads its values by the runs"
	{ #( 1 1 1 ). #( 1 1 ). #( 2 ). #() } do: [ :replacementRuns |
		{ #( #x #y ). #( #x #y #w ). #( #b ). #() } do: [ :replacementValues |
			replacementRuns size = replacementValues size ifFalse: [
				#( #( 1 0 ) #( 1 2 ) #( 1 7 ) #( 1 8 ) #( 3 4 ) #( 4 3 ) #( 6 5 ) #( 8 7 ) #( 9 8 ) ) do: [ :indexes |
					cases add: [ { (RunArray runs: #( 2 3 3 ) values: #( #a #b #c )). (RunArray runs: replacementRuns copy values: replacementValues copy). indexes first. indexes second } ] ] ] ] ].
	"a cache that does not hold, at lastIndex from 0 to 4 (and 9), for start = 1 (stop 1 to 3, Pharo's first at:setRunOffsetAndValue: is at stop + 1: it uses the cache up to lastIndex = stop + 1) and for start 2 and 3 (at 1: it uses the cache up to lastIndex = 1)"
	#( 0 1 2 3 4 9 ) do: [ :cached |
		#( #( 1 1 ) #( 1 2 ) #( 1 3 ) #( 2 2 ) #( 3 4 ) ) do: [ :indexes |
			cases add: [
				| array |
				array := RunArray runs: #( 2 2 2 2 ) copy values: #( #a #b #c #d ) copy.
				array instVarNamed: #lastIndex put: cached; instVarNamed: #lastRun put: 1; instVarNamed: #lastOffset put: 0.
				{ array. (RunArray runs: #( 1 ) values: #( #x )). indexes first. indexes second } ] ] ].
	"an empty replacement whose cache is set (removeAll keeps it): the whole copy answers a new RunArray, not a copy of it; and prefixes, edits and appends with it"
	#( #( 1 4 ) #( 1 9 ) #( 1 1 ) #( 1 0 ) #( 2 3 ) #( 5 4 ) #( 3 2 ) ) do: [ :indexes |
		cases add: [
			| replacement |
			replacement := RunArray runs: #( 3 ) copy values: #( #y ) copy.
			replacement at: 2.
			replacement removeAll.
			{ (RunArray runs: #( 2 2 ) values: #( #a #b )). replacement. indexes first. indexes second } ] ].
	cases do: [ :make | self assert: (self runCopyReplace: make value) sameAs: (self pharo: [ self runCopyReplace: make value ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testOddRuns [
	"Receivers of 3 to 40 runs with one run that is negative, a Float, a Fraction, a LargeInteger, nil, a Point, or SmallInteger maxVal (the sum of the runs is then a LargeInteger), at each place, and the indexes around it, or from 1 (where the override sends self size first, then checks the runs with naturalSize or naturalRuns): Pharo's code runs, and answers or fails as without the override"

	#( 3 9 17 40 ) do: [ :count |
		{ -1. -5. 2.5. 0.0. 1 / 2. (2 raisedTo: 64). nil. 1 @ 1. SmallInteger maxVal } do: [ :odd |
			1 to: count do: [ :place |
				| indexes |
				indexes := OrderedCollection new.
				#( 1 2 3 5 ) do: [ :start |
					#( 0 1 4 ) do: [ :length | indexes add: { place - 1 * 2 + start. place - 1 * 2 + start + length - 1 } ] ].
				#( 0 2 ) do: [ :stop | indexes add: { 1. stop } ].
				indexes add: { 1. count * 2 - 4 }.
				indexes do: [ :pair |
					| make |
					make := [
					        | runs |
					        runs := Array new: count withAll: 2.
					        runs at: place put: odd.
					        (place < count and: [ odd class == Fraction ]) ifTrue: [ runs at: place + 1 put: 3 / 2 ].
					        {
						        (RunArray runs: runs values: ((1 to: count) collect: [ :index | self valuePool at: index \\ 3 + 1 ])).
						        (RunArray runs: #( 1 ) copy values: { self valuePool at: 3 }).
						        pair first.
						        pair second } ].
					self assert: (self runCopyReplace: make value) sameAs: (self pharo: [ self runCopyReplace: make value ]) ] ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testSubclass [
	"A receiver or a replacement of a subclass of RunArray runs Pharo's code, which sends it its own methods"

	| make |
	make := [ :receiverClass :replacementClass |
	        {
		        (receiverClass runs: #( 2 3 4 ) copy values: #( #a #b #c ) copy).
		        (replacementClass runs: #( 1 ) copy values: #( #b ) copy).
		        3.
		        4 } ].
	{ { VMPrimitiveOverridesRunArray. RunArray }. { RunArray. VMPrimitiveOverridesRunArray }. { VMPrimitiveOverridesRunArray. VMPrimitiveOverridesRunArray } } do: [ :classes |
		| fast pharo |
		fast := self runCopyReplace: (make value: classes first value: classes second).
		pharo := self pharo: [ self runCopyReplace: (make value: classes first value: classes second) ].
		self assert: fast sameAs: pharo.
		self assert: (fast first isArray and: [ fast first first == #runArray ]) ].
	self assert: (VMPrimitiveOverridesRunArray runs: #( 2 3 4 ) values: #( #a #b #c )) size equals: 10
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testMicrodown [
	"A rendering of Microdown into a Text, both ways"

	| source fast pharo |
	source := String streamContents: [ :stream |
		          1 to: 60 do: [ :index |
			          stream
				          nextPutAll: '# Section ';
				          print: index;
				          cr;
				          nextPutAll: 'Some **bold** and _italic_ text with `code` and more ';
				          print: index;
				          cr;
				          nextPutAll: '- an item';
				          cr;
				          nextPutAll: '- another **item**';
				          cr;
				          cr ] ].
	(Smalltalk globals includesKey: #Microdown) ifFalse: [ ^ self skip: 'no Microdown' ].
	pharo := self pharo: [ (Smalltalk globals at: #Microdown) asRichText: source ].
	fast := (Smalltalk globals at: #Microdown) asRichText: source.
	self assert: fast string equals: pharo string.
	self assert: fast runs runs equals: pharo runs runs.
	"the attributes are made again by each rendering: their printStrings"
	self assert: (fast runs values collect: [ :each | each printString ]) equals: (pharo runs values collect: [ :each | each printString ]).
	self assert: fast printString equals: pharo printString
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testOverrideIsPresent [

	self assert: (RunArray >> #copyReplaceFrom:to:with:) package name equals: 'VM-Plugins-Primitives-Overrides-Text'.
	"the methods of Pharo that the fast path stands for"
	self assert: (RunArray lookupSelector: #copyFrom:to:) methodClass equals: RunArray.
	self assert: (RunArray lookupSelector: #,) methodClass equals: RunArray.
	self assert: (RunArray lookupSelector: #at:setRunOffsetAndValue:) methodClass equals: RunArray.
	self assert: (RunArray lookupSelector: #size) methodClass equals: RunArray
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testTextSequences [
	"The same random operations on Texts both ways: the same strings, runs, attributes, caches and answers after each"

	| random |
	random := Random seed: 1129.
	150 timesRepeat: [
		| seed |
		seed := random nextInteger: 1000000000.
		self assert: (self textSequence: seed) sameAs: (self pharo: [ self textSequence: seed ]) ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> textSequence: seed [
	"The snapshots after each of 40 random operations on a Text, from seed"

	| random text snapshots stream |
	random := Random seed: seed.
	text := self randomText: random.
	stream := (random nextInteger: 2) = 1
		          ifTrue: [ WriteStream on: '' asText ]
		          ifFalse: [ TextStream on: (Text new: 5) ].
	snapshots := OrderedCollection new.
	40 timesRepeat: [
		| operation size start stop answer |
		operation := random nextInteger: 15.
		size := text size.
		start := (random nextInteger: size + 2) - 1 max: 1.
		stop := start - 1 + (random nextInteger: (size - start + 2 max: 1)) - 1.
		answer := self outcome: [
			          operation = 1 ifTrue: [ text replaceFrom: start to: stop with: (self randomText: random) ].
			          operation = 2 ifTrue: [ stream nextPutAll: (self randomText: random). stream contents ].
			          operation = 3 ifTrue: [ text addAttribute: (self attributes at: (random nextInteger: 6)) from: start to: stop. text ].
			          operation = 4 ifTrue: [ text removeAttribute: (self attributes at: (random nextInteger: 6)) from: start to: stop. text ].
			          operation = 5 ifTrue: [ text := text copyReplaceFrom: start to: stop with: (self randomText: random) ].
			          operation = 6 ifTrue: [ text := text , (self randomText: random) ].
			          operation = 7 ifTrue: [ text reversed ].
			          operation = 8 ifTrue: [ text copyFrom: start to: stop ].
			          operation = 9 ifTrue: [ text append: (self randomText: random). text ].
			          operation = 10 ifTrue: [ text prepend: 'xy'. text ].
			          operation = 11 ifTrue: [ size > 0 ifTrue: [ text runs at: start put: { self attributes at: (random nextInteger: 6) } ]. text ].
			          operation = 12 ifTrue: [ text runs mapValues: [ :each | each copyWith: self attributes first ]. text ].
			          operation = 13 ifTrue: [ text runs coalesce. text ].
			          operation = 14 ifTrue: [ text replaceFrom: start to: stop with: 'plain' ].
			          operation = 15 ifTrue: [ stream nextPutAll: 'abc'. stream contents ] ].
		snapshots
			add: operation;
			add: answer;
			add: (self snapshot: text);
			add: text printString;
			add: text asString;
			add: (text runs size) ].
	^ snapshots asArray
]

{ #category : 'data' }
VMPrimitiveOverridesRunArrayTest >> valuePool [
	"Values that are equal and not the same, and others; the same objects for both ways"

	^ pool ifNil: [ pool := {
		  (Array new: 0).
		  (Array new: 0).
		  (Array with: TextEmphasis bold).
		  (Array with: TextEmphasis bold).
		  (Array with: TextEmphasis italic).
		  1.
		  1.0.
		  nil.
		  'a' copy.
		  'a' copy } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> value: x sameAs: y [

	x == y ifTrue: [ ^ true ].
	^ x class == Array and: [ y class == Array and: [ x size = y size and: [ (1 to: x size) allSatisfy: [ :index | (x at: index) == (y at: index) ] ] ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> comparisonChain: seed [
	"Six copies, each of the answer of the one before (when it is a RunArray with runs), made from seed, with values that record the comparisons sent to them: after each, the snapshot of the answer and of the receiver (the values as their places among the 8 values made here), and the comparisons recorded during the copy"

	| random context pool make receiver results snapshot |
	random := Random seed: seed.
	context := {
		           OrderedCollection new.
		           nil }.
	pool := (1 to: 8) collect: [ :index | VMPrimitiveOverridesLoggedValue tag: index \\ 3 context: context ].
	make := [ :count |
	        RunArray
		        runs: ((1 to: count) collect: [ :index |
				         (random nextInteger: 8) = 1
					         ifTrue: [ 0 ]
					         ifFalse: [ random nextInteger: 3 ] ])
		        values: ((1 to: count) collect: [ :index | pool at: (random nextInteger: pool size) ]) ].
	snapshot := [ :array |
	            (array isKindOf: RunArray)
		            ifTrue: [
			            {
				            array runs copy.
				            (array values collect: [ :each | pool identityIndexOf: each ]).
				            (array instVarNamed: #lastIndex).
				            (array instVarNamed: #lastRun).
				            (array instVarNamed: #lastOffset) } ]
		            ifFalse: [ array ] ].
	receiver := make value: ((random nextInteger: 5) = 1
			             ifTrue: [ 100 + (random nextInteger: 100) ]
			             ifFalse: [ random nextInteger: 20 ]).
	results := OrderedCollection new.
	6 timesRepeat: [
		| size start stop replacement answer |
		size := receiver size.
		(random nextInteger: 3) = 1 ifTrue: [ [ receiver at: (random nextInteger: size + 1) ] on: Error do: [ :error | ] ].
		start := random nextInteger: size + 1.
		stop := start - 1 + (random nextInteger: size - start + 3) - 1.
		replacement := make value: (random nextInteger: 4) - 1.
		context first removeAll.
		context at: 2 put: receiver.
		answer := [ receiver copyReplaceFrom: start to: stop with: replacement ]
			          on: Error
			          do: [ :error | error class name ].
		context at: 2 put: nil.
		results
			add: (snapshot value: answer);
			add: (snapshot value: receiver);
			add: context first asArray.
		((answer isKindOf: RunArray) and: [ answer runs notEmpty ]) ifTrue: [ receiver := answer ] ].
	^ results asArray
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> loggedCase: aBlock [
	"The outcome of copyReplaceFrom:to:with: of the inputs { receiver. replacement. start. stop } that aBlock answers from a context of VMPrimitiveOverridesLoggedValue, the snapshot of the receiver, and the comparisons recorded"

	| context inputs outcome |
	context := {
		           OrderedCollection new.
		           nil }.
	inputs := aBlock value: context.
	context at: 2 put: inputs first.
	outcome := self outcome: [ inputs first copyReplaceFrom: (inputs at: 3) to: (inputs at: 4) with: inputs second ].
	context at: 2 put: nil.
	^ {
		  outcome printString.
		  (self snapshot: inputs first) printString.
		  context first asArray }
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testComparisons [
	"Values that record the comparisons sent to them: the same messages (= and ~=), to the same values with the same arguments, in the same order, and the receiver's cache at each as with Pharo's code, over 1,000 chains of 6 copies"

	| random |
	random := Random seed: 20261130.
	1000 timesRepeat: [
		| seed |
		seed := random nextInteger: 1000000000.
		self assert: (self comparisonChain: seed) equals: (self pharo: [ self comparisonChain: seed ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testErrorsInMerges [
	"A first or last run of the replacement that is not a SmallInteger, where Pharo's code adds it to a run of the receiver (it merges the values at a join): the same error or answer, the receiver's cache as Pharo's code leaves it, the same comparisons before"

	| cases |
	cases := OrderedCollection new.
	#( nil 'x' 1.5 #large ) do: [ :odd |
		| run |
		run := odd == #large
			       ifTrue: [ 2 raisedTo: 70 ]
			       ifFalse: [ odd ].
		"merge at the first join"
		cases add: [ :context | {
				(RunArray runs: #( 2 2 ) copy values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context. VMPrimitiveOverridesLoggedValue tag: 2 context: context }).
				(RunArray runs: { run } values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context }).
				2.
				2 } ].
		"merge at the second join"
		cases add: [ :context | {
				(RunArray runs: #( 2 2 ) copy values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context. VMPrimitiveOverridesLoggedValue tag: 2 context: context }).
				(RunArray runs: { 1. run } values: { VMPrimitiveOverridesLoggedValue tag: 3 context: context. VMPrimitiveOverridesLoggedValue tag: 2 context: context }).
				2.
				2 } ].
		"merges at both joins, through one run"
		cases add: [ :context | {
				(RunArray runs: #( 2 2 ) copy values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context. VMPrimitiveOverridesLoggedValue tag: 1 context: context }).
				(RunArray runs: { run } values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context }).
				2.
				2 } ].
		"merge at the first join of a replacement of two runs, the odd one first; and at both joins"
		cases add: [ :context | {
				(RunArray runs: #( 2 2 ) copy values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context. VMPrimitiveOverridesLoggedValue tag: 2 context: context }).
				(RunArray runs: { run. 1 } values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context. VMPrimitiveOverridesLoggedValue tag: 3 context: context }).
				2.
				2 } ].
		cases add: [ :context | {
				(RunArray runs: #( 2 2 ) copy values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context. VMPrimitiveOverridesLoggedValue tag: 2 context: context }).
				(RunArray runs: { run. 1 } values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context. VMPrimitiveOverridesLoggedValue tag: 2 context: context }).
				2.
				2 } ].
		"no merge"
		cases add: [ :context | {
				(RunArray runs: #( 2 2 ) copy values: { VMPrimitiveOverridesLoggedValue tag: 1 context: context. VMPrimitiveOverridesLoggedValue tag: 2 context: context }).
				(RunArray runs: { run } values: { VMPrimitiveOverridesLoggedValue tag: 3 context: context }).
				2.
				2 } ] ].
	cases do: [ :make | self assert: (self loggedCase: make) equals: (self pharo: [ self loggedCase: make ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testMinimum [
	"The switch: runsHidden (SmallInteger maxVal) while hidden, the minimum of this VM else, never nil (the baseline's textOverridesPreLoad replaces a nil); under minimums of 100 and 1,000 runs (Pharo's code for fewer runs) every answer is still Pharo's"

	| random |
	self assert: VMPrimitiveTextOverrides runsMinimumOfThisVM equals: (Smalltalk vm isRunningCogit
			 ifTrue: [ 0 ]
			 ifFalse: [ 100 ]).
	self assert: VMPrimitiveTextOverrides runsMinimum equals: 0.
	VMPrimitiveTextOverrides runsMinimum: 5 during: [
		VMPrimitiveOverrides hidden: true.
		[ self assert: VMPrimitiveTextOverrides runsMinimum equals: SmallInteger maxVal ] ensure: [ VMPrimitiveOverrides hidden: false ].
		self assert: VMPrimitiveTextOverrides runsMinimum equals: VMPrimitiveTextOverrides runsMinimumOfThisVM ].
	self assert: VMPrimitiveTextOverrides runsHidden equals: SmallInteger maxVal.
	{ nil. 0. 7 } do: [ :value |
		VMPrimitiveTextOverrides runsMinimum: value during: [
			(Smalltalk globals at: #BaselineOfVMPluginsPrimitives) new textOverridesPreLoad.
			self assert: VMPrimitiveTextOverrides runsMinimum equals: (value
					 ifNil: [ VMPrimitiveTextOverrides runsMinimumOfThisVM ]
					 ifNotNil: [ value ]) ] ].
	self assert: VMPrimitiveTextOverrides runsMinimum equals: 0.
	"the doits around a load of -Text-Support: Pharo's code while its methods are installed, then the switch as hidden gives it"
	VMPrimitiveTextOverrides runsMinimum: 0 during: [
		(Smalltalk globals at: #BaselineOfVMPluginsPrimitives) new textSupportPreLoad.
		self assert: VMPrimitiveTextOverrides runsMinimum equals: SmallInteger maxVal.
		(Smalltalk globals at: #BaselineOfVMPluginsPrimitives) new textSupportPostLoad.
		self assert: VMPrimitiveTextOverrides runsMinimum equals: VMPrimitiveTextOverrides runsMinimumOfThisVM ].
	VMPrimitiveTextOverrides runsMinimum: 0 during: [
		VMPrimitiveOverrides hidden: true.
		[
		Smalltalk globals at: #VMPrimitiveTextOverridesRuns put: 0.
		(Smalltalk globals at: #BaselineOfVMPluginsPrimitives) new textSupportPostLoad.
		self assert: VMPrimitiveTextOverrides runsMinimum equals: SmallInteger maxVal ] ensure: [ VMPrimitiveOverrides hidden: false ] ].
	self assert: VMPrimitiveTextOverrides runsMinimum equals: 0.
	random := Random seed: 7.
	#( 100 1000 ) do: [ :minimum |
		VMPrimitiveTextOverrides runsMinimum: minimum during: [
			600 timesRepeat: [
				self
					assertCopyReplaceSeed: (random nextInteger: 1000000000)
					runs: ((random nextInteger: 3) = 1
							 ifTrue: [ 90 + (random nextInteger: 30) ]
							 ifFalse: [ random nextInteger: 12 ]) ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testPackages [
	"The override and the methods it sends are in VM-Plugins-Primitives-Overrides-Text and -Text-Support, which no older version of the baseline names, and send no selector of VM-Plugins-Primitives-Overrides or -Overrides-Support, which an older version replaces: loading one leaves them working"

	| helpers older sent |
	self assert: (RunArray >> #copyReplaceFrom:to:with:) package name equals: 'VM-Plugins-Primitives-Overrides-Text'.
	helpers := #( #copyReplaceRunsFrom:to:with: #copyRuns:values:upTo:offset:with:values:merging:from:first:upTo:offset:merging:rest:stop: #takeRuns:values: #naturalSize #naturalRuns #naturalRunsSize #hasNaturalRuns #cacheHoldsFirstRun #cacheHoldsRunAt: #loadCacheAt:size:from:sum: ) collect: [ :each | RunArray >> each ].
	helpers do: [ :each | self assert: each package name equals: 'VM-Plugins-Primitives-Overrides-Text-Support' ].
	self assert: VMPrimitiveTextOverrides package name equals: 'VM-Plugins-Primitives-Overrides-Text-Support'.
	older := Set new.
	#( 'VM-Plugins-Primitives-Overrides' 'VM-Plugins-Primitives-Overrides-Support' ) do: [ :name |
		(PackageOrganizer default packageNamed: name) methods do: [ :each | older add: each selector ] ].
	self assert: (older includes: #copyReplaceFrom:to:with:) not.
	sent := Set new.
	({ RunArray >> #copyReplaceFrom:to:with: } , helpers) do: [ :each | sent addAll: each messages ].
	self assert: (sent select: [ :each | older includes: each ]) asArray equals: #().
	"VMPrimitiveTextOverrides sends VMPrimitiveOverrides only hidden, which every version has (hidden: is its own)"
	sent := Set new.
	VMPrimitiveTextOverrides class methods do: [ :each | sent addAll: each messages ].
	self assert: (sent select: [ :each | older includes: each ]) asSet equals: #( #hidden #hidden: ) asSet.
	self assert: (VMPrimitiveTextOverrides class methods select: [ :each | each hasLiteral: (Smalltalk globals associationAt: #VMPrimitiveOverrides) ]) size equals: 2
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testReadOnly [
	"A read-only receiver: as many ModificationForbidden as Pharo's code signals (its at:setRunOffsetAndValue: writes the cache), resumed without the store, and the same answer; a whole copy writes nothing"

	#( #( 3 4 ) #( 1 9 ) #( 1 3 ) #( 10 9 ) #( 5 4 ) ) do: [ :indexes |
		| run |
		run := [
		       | receiver count answer |
		       receiver := RunArray runs: #( 2 3 4 ) copy values: #( #a #b #c ) copy.
		       receiver at: 2.
		       receiver beReadOnlyObject.
		       count := 0.
		       answer := [ receiver copyReplaceFrom: indexes first to: indexes second with: (RunArray runs: #( 1 ) values: #( #d )) ]
			                 on: ModificationForbidden
			                 do: [ :error |
				                 count := count + 1.
				                 error resumeUnchecked: nil ].
		       receiver beWritableObject.
		       {
			       (self snapshot: answer).
			       (self snapshot: receiver).
			       count } ].
		self assert: run value sameAs: (self pharo: run) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testWithoutItsSupport [
	"When VM-Plugins-Primitives-Overrides-Text-Support is removed, Monticello sends VMPrimitiveTextOverrides class>>#unload, which sets the switch to runsHidden and unregisters the class from the SessionManager: the override then runs Pharo's code and sends none of the methods of that package. Here unload is sent, then the methods are taken out of their classes: Texts work, and answer what Pharo's code answers; initialize sets the switch and the registration again"

	| support methods blocks expected actual |
	support := PackageOrganizer default packageNamed: 'VM-Plugins-Primitives-Overrides-Text-Support'.
	blocks := {
		          [
		          | stream |
		          stream := WriteStream on: '' asText.
		          1 to: 30 do: [ :index | stream nextPutAll: ('ab' asText addAttribute: (self attributes at: index \\ 3 + 1); yourself) ].
		          stream contents ].
		          [ 'hello world' asText addAttribute: self attributes first from: 2 to: 5; yourself ].
		          [ 'hello' asText addAttribute: self attributes second; yourself ].
		          [ ('abc' asText addAttribute: self attributes first; yourself) , ('def' asText addAttribute: self attributes third; yourself) ] }.
	expected := self pharo: [ blocks collect: [ :each | self snapshot: each value ] ].
	methods := support methods asArray.
	self assert: methods size >= 10.
	self assert: (SessionManager default hasRegistered: VMPrimitiveTextOverrides name).
	[
	VMPrimitiveTextOverrides unload.
	self assert: VMPrimitiveTextOverrides runsMinimum equals: SmallInteger maxVal.
	self deny: (SessionManager default hasRegistered: VMPrimitiveTextOverrides name).
	methods do: [ :each | each methodClass methodDict removeKey: each selector ].
	self deny: (RunArray includesSelector: #copyReplaceRunsFrom:to:with:).
	actual := blocks collect: [ :each | self snapshot: each value ] ] ensure: [
		methods do: [ :each | each methodClass methodDict at: each selector put: each ].
		VMPrimitiveTextOverrides initialize ].
	self assert: actual sameAs: expected.
	self assert: VMPrimitiveTextOverrides runsMinimum equals: VMPrimitiveTextOverrides runsMinimumOfThisVM.
	self assert: (SessionManager default hasRegistered: VMPrimitiveTextOverrides name).
	self assert: (RunArray includesSelector: #copyReplaceRunsFrom:to:with:)
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testFastPathTaken [
	"The override calls copyReplaceRunsFrom:to:with: for a receiver of at least as many runs as the switch, not for fewer, nor while it is runsHidden (SmallInteger maxVal); appends and attributes of Texts reach it. A method that counts its calls, and answers nil (Pharo's code then runs), takes its place meanwhile"

	| original spy calls two one replacement |
	original := RunArray >> #copyReplaceRunsFrom:to:with:.
	Smalltalk globals at: #VMPrimitiveOverridesRunArraySpyCalls put: 0.
	spy := RunArray compiler compile: 'copyReplaceRunsFrom: start to: stop with: replacement
	VMPrimitiveOverridesRunArraySpyCalls := VMPrimitiveOverridesRunArraySpyCalls + 1.
	^ nil'.
	calls := [ :minimum :block |
	         Smalltalk globals at: #VMPrimitiveOverridesRunArraySpyCalls put: 0.
	         VMPrimitiveTextOverrides runsMinimum: minimum during: block.
	         Smalltalk globals at: #VMPrimitiveOverridesRunArraySpyCalls ].
	two := [ (RunArray runs: #( 2 3 ) values: #( #a #b )) copyReplaceFrom: 2 to: 2 with: replacement ].
	one := [ (RunArray runs: #( 5 ) values: #( #a )) copyReplaceFrom: 2 to: 2 with: replacement ].
	replacement := RunArray runs: #( 1 ) values: #( #c ).
	[
	RunArray methodDict at: #copyReplaceRunsFrom:to:with: put: spy.
	#copyReplaceRunsFrom:to:with: flushCache.
	self assert: (calls value: 0 value: two) equals: 1.
	self assert: (calls value: 0 value: one) equals: 1.
	self assert: (calls value: 2 value: two) equals: 1.
	self assert: (calls value: 2 value: one) equals: 0.
	self assert: (calls value: 3 value: two) equals: 0.
	self assert: (calls value: SmallInteger maxVal value: two) equals: 0.
	self assert: (calls value: 0 value: [
			 | stream |
			 stream := WriteStream on: '' asText.
			 stream nextPutAll: 'ab' asText; nextPutAll: ('cd' asText addAttribute: self attributes first; yourself).
			 stream contents addAttribute: self attributes second from: 2 to: 3 ]) >= 3 ] ensure: [
		RunArray methodDict at: #copyReplaceRunsFrom:to:with: put: original.
		#copyReplaceRunsFrom:to:with: flushCache.
		Smalltalk globals removeKey: #VMPrimitiveOverridesRunArraySpyCalls ifAbsent: [ ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testResumedErrors [
	"A run that is nil or a Symbol, which RunArray>>#size and at:setRunOffsetAndValue: cannot add or compare, under a handler that counts the signals and resumes them with a number (returns, for one that cannot be resumed): as many signals as with Pharo's code, and the same answer and receiver; for start = 1 the override sends self size first, and once"

	#( #( 1 2 ) #( 1 9 ) #( 1 20 ) #( 3 4 ) #( 8 7 ) ) do: [ :indexes |
		#( nil #x ) do: [ :odd |
			#( 0 1 5 ) do: [ :resumed |
				| run |
				run := [
				       | receiver count answer |
				       receiver := RunArray runs: { 2. odd. 3. 2 } values: #( #a #b #c #d ) copy.
				       count := 0.
				       answer := [ receiver copyReplaceFrom: indexes first to: indexes second with: (RunArray runs: #( 1 ) values: #( #e )) ]
					                 on: Error
					                 do: [ :error |
						                 count := count + 1.
						                 (count > 20 or: [ error isResumable not ])
							                 ifTrue: [ error return: { #returned. error class name. count } ]
							                 ifFalse: [ error resume: resumed ] ].
				       {
					       (self snapshot: answer).
					       (self snapshot: receiver).
					       count } ].
				self assert: run value sameAs: (self pharo: run) ] ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRunArrayTest >> changedCase: aChange at: entry start: start stop: stop replacement: replacementSpec [
	"A copy of a receiver of 5 runs of 3 whose values record the comparisons, during which, when the log reaches entry, aChange is sent to the receiver: the outcome, the receiver's snapshot, what at: answers for each of its indexes and what it answers for a new RunArray of the receiver's runs and values, and the comparisons"

	| context make receiver replacement outcome reads fresh |
	context := {
		           OrderedCollection new.
		           nil.
		           nil }.
	make := [ :tag | VMPrimitiveOverridesLoggedValue tag: tag context: context ].
	receiver := RunArray runs: #( 3 3 3 3 3 ) copy values: ((1 to: 5) collect: [ :index | make value: index ]).
	replacement := RunArray runs: replacementSpec first copy values: (replacementSpec second collect: [ :tag | make value: tag ]).
	context at: 2 put: receiver.
	context at: 3 put: entry -> [ aChange value: receiver ].
	outcome := self outcome: [ receiver copyReplaceFrom: start to: stop with: replacement ].
	context at: 2 put: nil.
	context at: 3 put: nil.
	reads := [ :array | [ (1 to: array size) collect: [ :index | (array at: index) printString ] ] on: Error do: [ :error | error class name ] ].
	fresh := RunArray runs: receiver runs copy values: receiver values copy.
	^ {
		  outcome printString.
		  (self snapshot: receiver) printString.
		  (reads value: receiver).
		  (reads value: fresh).
		  context first asArray }
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testCacheWrittenDuringComparison [
	"A value whose = writes one slot of the receiver's cache (lastIndex, lastRun or lastOffset) directly, during the first or the second comparison: the same answer, receiver and comparisons as with Pharo's code (after the first comparison the override checks the three slots, and the rest is then Pharo's code)"

	| changes |
	changes := {
		           [ :receiver | receiver instVarNamed: #lastIndex put: (receiver instVarNamed: #lastIndex) + 1 ].
		           [ :receiver | receiver instVarNamed: #lastRun put: (receiver instVarNamed: #lastRun) + 1 ].
		           [ :receiver | receiver instVarNamed: #lastOffset put: (receiver instVarNamed: #lastOffset) + 1 ].
		           [ :receiver | receiver instVarNamed: #lastOffset put: 0 ] }.
	changes do: [ :change |
		#( 1 2 3 ) do: [ :entry |
			#( #( 4 6 ) #( 8 7 ) #( 7 9 ) #( 16 15 ) #( 13 15 ) #( 2 14 ) ) do: [ :indexes |
				{ { #( 2 ). #( 9 ) }. { #( 2 ). #( 1 ) }. { #( 1 2 ). #( 2 3 ) } } do: [ :replacement |
					| case |
					case := [ self changedCase: change at: entry start: indexes first stop: indexes second replacement: replacement ].
					self assert: case value equals: (self pharo: case) ] ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testChangedDuringComparison [
	"A value whose = changes the receiver during a comparison, through RunArray's own messages that hold new Arrays or empty the cache after them (at:put:, addFirst:, addLast:, removeAll, mapValues:, at:, a coalesce that merges nothing): the same answer, receiver and comparisons as with Pharo's code, during the first comparison (the rest is then Pharo's code) as during the second; and the receiver answers at: as a new RunArray of its runs and values does, so its cache holds"

	| changes |
	changes := {
		           [ :receiver | receiver at: 8 put: #q ].
		           [ :receiver | receiver at: receiver size put: #q ].
		           [ :receiver | receiver at: 2 put: #q ].
		           [ :receiver | receiver addFirst: #z ].
		           [ :receiver | receiver addLast: #z ].
		           [ :receiver | receiver addLast: (receiver at: receiver size) ].
		           [ :receiver | receiver removeAll ].
		           [ :receiver | receiver mapValues: [ :each | #m ] ].
		           [ :receiver | receiver at: 13 ].
		           [ :receiver | receiver coalesce ] }.
	changes do: [ :change |
		#( 1 2 3 4 5 ) do: [ :entry |
			#( #( 4 6 ) #( 8 7 ) #( 7 9 ) #( 16 15 ) #( 13 15 ) #( 1 2 ) #( 1 0 ) #( 2 14 ) ) do: [ :indexes |
				{ { #( 2 ). #( 9 ) }. { #( 2 ). #( 1 ) }. { #( 1 2 ). #( 2 3 ) }. { #( 1 ). #( 5 ) }. { #(). #() } } do: [ :replacement |
					| case fast |
					case := [ self changedCase: change at: entry start: indexes first stop: indexes second replacement: replacement ].
					fast := case value.
					self assert: fast equals: (self pharo: case).
					self assert: (fast at: 3) equals: (fast at: 4) ] ] ] ]
]
