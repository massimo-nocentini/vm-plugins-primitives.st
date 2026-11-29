"
I check the override of `RunArray>>#copyReplaceFrom:to:with:` (behind the appends, replacements, concatenations and attributes of Texts): on generated RunArrays and Texts, everything that can be seen of the answer and of the receiver is what Pharo's code gives, which the same override runs with `VMPrimitiveOverrides hidden: true`: the runs, the values (the same objects, slot by slot), the cache `lastIndex`, `lastRun`, `lastOffset` of the answer and of the receiver, and the errors.

The RunArrays have from 1 to 300 runs, of lengths 0 to 4, and values among equal objects that are not the same (empty Arrays, Arrays of attributes, 1 and 1.0, nil); their cache is empty, loaded by `at:` of an index from -1 to the size + 2 (also beyond the size + 1, where `at:setRunOffsetAndValue:` answers past the last run), or one that does not hold (as `coalesce` leaves it); some have runs that are negative, Floats, Fractions, LargeIntegers, nil or Points. The replacements are RunArrays of 0 to 5 runs (with zero or Float runs), the receiver itself, or an Array. The indexes go from -1 to the size + 3, `stop` from `start - 3` on, and some are Floats or nil.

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

	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: false ]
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
	"The outcome of copyReplaceFrom:to:with: of inputs { receiver. replacement. start. stop }, then the snapshots of the receiver and the replacement"

	| outcome |
	outcome := self outcome: [ inputs first copyReplaceFrom: (inputs at: 3) to: (inputs at: 4) with: inputs second ].
	^ {
		  outcome.
		  (self snapshot: inputs first).
		  (self snapshot: inputs second).
		  (inputs third) printString.
		  (inputs at: 4) printString }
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
	cases do: [ :make | self assert: (self runCopyReplace: make value) sameAs: (self pharo: [ self runCopyReplace: make value ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRunArrayTest >> testOddRuns [
	"Receivers of 3 to 40 runs with one run that is negative, a Float, a Fraction, a LargeInteger, nil or a Point, at each place, and the indexes around it: Pharo's code runs, and answers or fails as without the override"

	#( 3 9 17 40 ) do: [ :count |
		{ -1. -5. 2.5. 0.0. 1 / 2. (2 raisedTo: 64). nil. 1 @ 1 } do: [ :odd |
			1 to: count do: [ :place |
				#( 1 2 3 5 ) do: [ :start |
					#( 0 1 4 ) do: [ :length |
						| make |
						make := [
						        | runs |
						        runs := Array new: count withAll: 2.
						        runs at: place put: odd.
						        (place < count and: [ odd class == Fraction ]) ifTrue: [ runs at: place + 1 put: 3 / 2 ].
						        {
							        (RunArray runs: runs values: ((1 to: count) collect: [ :index | self valuePool at: index \\ 3 + 1 ])).
							        (RunArray runs: #( 1 ) copy values: { self valuePool at: 3 }).
							        (place - 1 * 2 + start).
							        (place - 1 * 2 + start + length - 1) } ].
						self assert: (self runCopyReplace: make value) sameAs: (self pharo: [ self runCopyReplace: make value ]) ] ] ] ] ]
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

	self assert: (RunArray >> #copyReplaceFrom:to:with:) package name equals: 'VM-Plugins-Primitives-Overrides'.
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
