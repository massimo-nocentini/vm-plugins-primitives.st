"
I check the override of `String>>#substrings:` (also behind `#substrings`): for every receiver and separators of mine the answer is what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`: the same class of the answer (an Array), the same pieces, each of the same class and new (not the receiver itself), or the same class of error. My receivers: ByteStrings and ByteSymbols, random ones of 0 to 40 characters drawn from separators, letters, NUL, DEL and characters from 128 to 255, and those that Pharo's code answers: WideStrings, WideSymbols and instances of a subclass of ByteString (`VMPrimitiveOverridesByteString`, whose pieces are of its class). My separators: ByteStrings (empty, repeated characters, NUL, characters above 127), ByteSymbols, CharacterSets (`CSSeparators`, made from strings, empty, all 256), and those that only Pharo's code answers: WideStrings, WideCharacterSets, a subclass of CharacterSet (`VMPrimitiveOverridesCharacterSet`, whose `includes:` is not its map), Arrays and Sets of Characters, Intervals, ByteArrays (whose `includes:` of a Character is false), a single Character (`includes:` not understood), nil. The comparisons run with each smallest size of a receiver split by a CharacterSet (`VMPrimitiveOverrides strtokSetSize`, 3 on Cog and 1 on the interpreter: both on every VM). `testCharacterSetChanged` checks that a CharacterSet changed between two calls is read again, `testCharacterSetChangedByAnotherProcess` that one changed by a process of a higher priority while the override reads it neither raises an error nor leaves bytes that differ from the map kept beside them, `testKeptMaps` that 8 maps are kept, found by the identity of the set or by an equal map, the bytes read from the copy, and that a map seen for the first time lets Pharo's code answer, `testCharacterSetsSpeed` that two sets in turn and a new set per call are not slower than Pharo's code, `testEmptyReceivers` that an empty receiver answers a new empty Array. Without the UtilsPlugin the override runs Pharo's code (`VMPrimitiveOverrides usesStrtok` is false), and the test of the fast path skips.
"
Class {
	#name : 'VMPrimitiveOverridesSubstringsTest',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> assertSubstringsOf: strings by: separators [
	"each of strings substrings: separators answers what Pharo's code answers, with each of #setSizes; the count of misses cleared, so that a CharacterSet is kept after its first call, even after the many sets of other calls"

	| outcomes pharo |
	outcomes := self setSizes collect: [ :size |
		            size ifNotNil: [ VMPrimitiveOverrides classPool at: #StrtokSetSize put: size ].
		            self clearMisses.
		            strings collect: [ :each | self outcomeOf: each by: separators ] ].
	pharo := self pharo: [ strings collect: [ :each | self outcomeOf: each by: separators ] ].
	outcomes do: [ :each |
		each with: pharo do: [ :outcome :expected | self assert: outcome equals: expected ] ]
]

{ #category : 'running' }
VMPrimitiveOverridesSubstringsTest >> defaultTimeLimit [
	"The WebAssembly VM runs the comparisons of Pharo's code in about 10 s"

	^ 60 seconds
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> outcomeOf: aString by: separators [
	"{ #value. the class of the answer. { { the class of each piece. the piece. whether it is aString } } } or { #error. the class of the error }"

	^ [
	  | answer |
	  answer := aString substrings: separators.
	  {
		  #value.
		  answer class.
		  (answer asArray collect: [ :each | {
				    each class.
				    each.
				    each == aString } ]) } ]
		  on: Error
		  do: [ :error | {
				  #error.
				  error class } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> keptMaps [
	"The entries of VMPrimitiveOverrides class>>#bytesOfCharacterSet: that are not nil, { a set. a copy of its map. nil or its bytes }"

	^ ((VMPrimitiveOverrides classPool at: #SeparatorMaps) ifNil: [ #(  ) ]) reject: [ :each | each isNil ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> assertKeptMapsAgree [
	"The bytes of each kept map are those of the copy beside them"

	self keptMaps do: [ :entry |
		(entry at: 3) ifNotNil: [ :bytes |
			self assert: bytes equals: ((0 to: 255) select: [ :each | ((entry at: 2) at: each + 1) ~= 0 ]) asByteArray ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> clearMisses [
	"Clear the count of the calls of bytesOfCharacterSet: that found no map: above 8, it keeps a new map only every 16th call"

	VMPrimitiveOverrides classPool at: #SeparatorMisses ifPresent: [ :misses | VMPrimitiveOverrides classPool at: #SeparatorMisses put: 0 ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> setSizes [
	"The values of StrtokSetSize that the comparisons run with: Cog's 3 and the interpreter's 1, or nil (the value of the VM) when the override runs Pharo's code"

	^ VMPrimitiveOverrides usesStrtok
		  ifTrue: [ #( 1 3 ) ]
		  ifFalse: [ #( nil ) ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> pharo: aBlock [

	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: false ]
]

{ #category : 'data' }
VMPrimitiveOverridesSubstringsTest >> alphabet [
	"The characters of my random strings: the separators of separatorsAnswered, letters, NUL, DEL and some above 127"

	^ String withAll: (#( 0 9 10 13 32 44 59 97 98 99 65 127 128 160 200 255 ) collect: [ :each | Character value: each ])
]

{ #category : 'data' }
VMPrimitiveOverridesSubstringsTest >> randomStringOf: size [

	| alphabet |
	alphabet := self alphabet.
	^ String new: size streamContents: [ :stream |
		  size timesRepeat: [ stream nextPut: (alphabet at: (random nextInteger: alphabet size)) ] ]
]

{ #category : 'data' }
VMPrimitiveOverridesSubstringsTest >> receivers [
	"ByteStrings and ByteSymbols, random and of the edge cases, instances of a subclass of ByteString, and WideStrings and WideSymbols"

	| strings |
	strings := OrderedCollection new.
	strings addAll: #( '' ',' ',,' 'a' 'a,' ',a' 'a,b' 'a,,b' ',a,,b,' 'abc def  ghi' ' a ' '1,name1,3/2' ).
	strings add: (String with: (Character value: 0)).
	strings add: (String with: $a with: (Character value: 0) with: $b).
	strings add: (String with: (Character value: 255) with: $, with: (Character value: 128)).
	strings add: (String new: 1000 withAll: $a).
	strings add: ((String new: 1000 withAll: $a) , ',' , (String new: 1000 withAll: $b)).
	0 to: 40 do: [ :size | 3 timesRepeat: [ strings add: (self randomStringOf: size) ] ].
	^ strings , (strings collect: [ :each | each asSymbol ]) , ((strings first: 20) collect: [ :each | VMPrimitiveOverridesByteString withAll: each ]) , {
		  'a,b' asWideString.
		  (WideString with: $a with: (Character value: 300) with: $, with: $b).
		  (WideString with: (Character value: 16r1F600) with: $  with: $x) asSymbol }
]

{ #category : 'data' }
VMPrimitiveOverridesSubstringsTest >> separatorsAnswered [
	"Separators for which the UtilsPlugin answers: ByteStrings, ByteSymbols and CharacterSets"

	| full |
	full := CharacterSet new.
	0 to: 255 do: [ :each | full add: (Character value: each) ].
	^ {
		  ''.
		  ','.
		  ',,'.
		  ', '.
		  ';,'.
		  'a'.
		  (String with: (Character value: 0)).
		  (String with: (Character value: 255) with: (Character value: 128)).
		  (String with: Character cr with: Character lf with: Character tab).
		  #','.
		  #'a,'.
		  (String classPool at: #CSSeparators).
		  CharacterSet separators.
		  (CharacterSet newFrom: ',;').
		  (CharacterSet newFrom: (String with: (Character value: 0) with: (Character value: 200))).
		  CharacterSet new.
		  full }
]

{ #category : 'data' }
VMPrimitiveOverridesSubstringsTest >> separatorsOfPharo [
	"Separators that only Pharo's code answers"

	^ {
		  ',' asWideString.
		  (WideString with: $, with: (Character value: 300)).
		  (WideCharacterSet newFrom: ', ').
		  #( $, $  ).
		  { $,. 44 }.
		  (Set withAll: ', ').
		  ($a to: $c).
		  (VMPrimitiveOverridesCharacterSet newFrom: ', ').
		  #[ 44 32 ].
		  $,.
		  nil }
]

{ #category : 'running' }
VMPrimitiveOverridesSubstringsTest >> setUp [

	super setUp.
	random := Random seed: 271828.
	self clearMisses.
	VMPrimitiveOverrides hidden: false
]

{ #category : 'running' }
VMPrimitiveOverridesSubstringsTest >> tearDown [

	VMPrimitiveOverrides hidden: false.
	super tearDown
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testCharacterSetChanged [
	"A CharacterSet changed since the last call, or another one with the same characters, is read again"

	| set other |
	set := CharacterSet newFrom: ','.
	self assert: ('a,b;c' substrings: set) equals: #( 'a' 'b;c' ).
	set add: $;.
	self assert: ('a,b;c' substrings: set) equals: #( 'a' 'b' 'c' ).
	set remove: $,.
	self assert: ('a,b;c' substrings: set) equals: #( 'a,b' 'c' ).
	other := CharacterSet newFrom: ';'.
	self assert: ('a,b;c' substrings: other) equals: #( 'a,b' 'c' ).
	other add: $b.
	self assert: ('a,b;c' substrings: other) equals: #( 'a,' 'c' ).
	self assert: ('a,b;c' substrings: set) equals: #( 'a,b' 'c' )
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testFastPath [
	"With the UtilsPlugin the override answers by the primitive, unless hidden: with hidden: true Pharo's code runs, and does not read a CharacterSet into the cache of bytesOfCharacterSet:"

	| set |
	VMPrimitiveOverrides hasStrtok ifFalse: [ ^ self skip: 'The VM has no UtilsPlugin' ].
	self assert: VMPrimitiveOverrides usesStrtok.
	self deny: (self pharo: [ VMPrimitiveOverrides usesStrtok ]).
	self assert: VMPrimitiveOverrides usesStrtok.
	self assert: ('a,b' primSplitBytesBy: ',' inclusive: false) equals: #( 'a' 'b' ).
	self assert: (#'a,b' primSplitBytesBy: #',' inclusive: false) equals: #( 'a' 'b' ).
	"the first call with a map not kept keeps it, the next one finds it"
	{ CharacterSet separators. (String classPool at: #CSSeparators) } do: [ :each |
		VMPrimitiveOverrides bytesOfCharacterSet: each.
		self assert: ('a b' substringsByCharacterSet: each) equals: #( 'a' 'b' ) ].
	self assert: ('' primSplitBytesBy: ',' inclusive: false) equals: #(  ).
	self assert: ('a,b' asWideString primSplitBytesBy: ',' inclusive: false) isNil.
	self assert: VMPrimitiveOverrides strtokSetSize equals: (Smalltalk vm isRunningCogit ifTrue: [ 3 ] ifFalse: [ 1 ]).
	self assert: (self pharo: [ VMPrimitiveOverrides strtokSetSize ]) equals: SmallInteger maxVal.
	"no kept map: another set with the same characters would answer for this one"
	VMPrimitiveOverrides classPool at: #SeparatorMaps put: nil.
	set := CharacterSet newFrom: ',;'.
	self pharo: [ self assert: ('a,b' substrings: set) equals: #( 'a' 'b' ) ].
	self deny: (self keptMaps anySatisfy: [ :entry | entry first == set ]).
	self assert: ('a,b' substrings: set) equals: #( 'a' 'b' ).
	self assert: (self keptMaps anySatisfy: [ :entry | entry first == set ]).
	self assert: ('a,b' substrings: set) equals: #( 'a' 'b' ).
	self assert: ('a,b' substringsByCharacterSet: set) equals: #( 'a' 'b' )
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testEmptyReceivers [
	"An empty receiver answers a new empty Array, as Pharo's code (its stream's contents), on both paths"

	| answers |
	answers := OrderedCollection new.
	#( true false ) do: [ :hidden |
		VMPrimitiveOverrides hidden: hidden.
		{ ''. #''. (VMPrimitiveOverridesByteString new: 0). '' asWideString } do: [ :each |
			{ ','. #','. (String classPool at: #CSSeparators). (CharacterSet newFrom: ',;'). #( $, ). nil } do: [ :separators |
				| answer |
				answer := each substrings: separators.
				self assert: answer class identicalTo: Array.
				self assert: answer isEmpty.
				self deny: (answers anySatisfy: [ :other | other == answer ]).
				answers add: answer ] ].
		self assert: '' substrings class identicalTo: Array ].
	VMPrimitiveOverrides hidden: false
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testKeptMaps [
	"bytesOfCharacterSet: answers nil for a map seen for the first time (Pharo's code answers), then the bytes of the copy kept with it: for the same set, and for another set with an equal map; it keeps 8 maps, and two sets in turn keep their bytes; the bytes are read from the kept copy, not from the set"

	| a b fresh first sets copy expected kept misses other |
	VMPrimitiveOverrides hasStrtok ifFalse: [ ^ self skip: 'The VM has no UtilsPlugin' ].
	a := CharacterSet newFrom: ',;'.
	b := CharacterSet newFrom: ' ='.
	VMPrimitiveOverrides classPool at: #SeparatorMaps put: nil.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: a) isNil.
	first := VMPrimitiveOverrides bytesOfCharacterSet: a.
	self assert: first equals: #[ 44 59 ].
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: b) isNil.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: b) equals: #[ 32 61 ].
	"in turn, each keeps its bytes"
	3 timesRepeat: [
		self assert: (VMPrimitiveOverrides bytesOfCharacterSet: a) identicalTo: first.
		self assert: (VMPrimitiveOverrides bytesOfCharacterSet: b) equals: #[ 32 61 ] ].
	"a new set with the same characters finds them"
	fresh := CharacterSet newFrom: ';,'.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: fresh) identicalTo: first.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: CharacterSet separators) isNil.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: CharacterSet separators) equals: #[ 9 10 12 13 32 ].
	self assert: ('a b' substrings: CharacterSet separators) equals: #( 'a' 'b' ).
	self assert: (self keptMaps select: [ :entry | entry first == a or: [ entry first == b ] ]) size equals: 2.
	self deny: (self keptMaps anySatisfy: [ :entry | entry first == fresh ]).
	"more sets than slots: the answers stay those of Pharo's code"
	sets := (1 to: 10) collect: [ :each | CharacterSet with: (Character value: each + 96) ].
	expected := sets collect: [ :each | self pharo: [ 'abcdefghij' substrings: each ] ].
	3 timesRepeat: [
		sets with: expected do: [ :each :pieces | self assert: ('abcdefghij' substrings: each) equals: pieces ] ].
	self assert: self keptMaps size equals: 8.
	self assertKeptMapsAgree.
	"a call whose set is not kept and whose map is found nowhere counts a miss, a map found in another set's entry clears the count, the set's own entry leaves it; above 8 misses (more maps in turn than slots), only every 16th such call looks for an equal map and keeps its own, the others answer nil"
	misses := [ VMPrimitiveOverrides classPool at: #SeparatorMisses ].
	kept := CharacterSet newFrom: '#'.
	VMPrimitiveOverrides classPool at: #SeparatorMisses put: 0.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: kept) isNil.
	self assert: misses value equals: 1.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: kept) equals: #[ 35 ].
	self assert: misses value equals: 1.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: (CharacterSet newFrom: '#')) equals: #[ 35 ].
	self assert: misses value equals: 0.
	VMPrimitiveOverrides classPool at: #SeparatorMisses put: 9.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: kept) equals: #[ 35 ].
	self assert: misses value equals: 9.
	fresh := CharacterSet newFrom: '#'.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: fresh) isNil.
	self assert: misses value equals: 10.
	self assert: ('a#b' substrings: fresh) equals: #( 'a' 'b' ).
	self assert: misses value equals: 11.
	VMPrimitiveOverrides classPool at: #SeparatorMisses put: 15.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: fresh) equals: #[ 35 ].
	self assert: misses value equals: 0.
	other := CharacterSet newFrom: '%'.
	VMPrimitiveOverrides classPool at: #SeparatorMisses put: 9.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: other) isNil.
	self deny: (self keptMaps anySatisfy: [ :entry | entry first == other ]).
	VMPrimitiveOverrides classPool at: #SeparatorMisses put: 15.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: other) isNil.
	self assert: (self keptMaps anySatisfy: [ :entry | entry first == other ]).
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: other) equals: #[ 37 ].
	"the bytes come from the copy beside them"
	copy := (CharacterSet newFrom: '.') byteArrayMap copy.
	self assert: (VMPrimitiveOverrides bytesOf: { a. copy. nil } in: (Array new: 4) at: 1) equals: #[ 46 ].
	"a changed set is read again, in its slot"
	self clearMisses.
	a add: $..
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: a) isNil.
	self assert: (VMPrimitiveOverrides bytesOfCharacterSet: a) equals: #[ 44 46 59 ].
	self assert: (self keptMaps select: [ :entry | entry first == a ]) size equals: 1
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testCharacterSetChangedByAnotherProcess [
	"A process of a higher priority adds and removes $, in a set every millisecond, while this one splits a string by it, after a split by another set: no error, each answer one of the two of Pharo's code, the kept bytes agree with the maps kept beside them (with bytes read from the live map, a set changed between the reads gave SubscriptOutOfBounds, NUL taken as a separator, and wrong answers kept for later calls), and once the changes stop the answer is Pharo's"

	| x y string stop toggler errors deadline answers count |
	VMPrimitiveOverrides hasStrtok ifFalse: [ ^ self skip: 'The VM has no UtilsPlugin' ].
	x := CharacterSet newFrom: ' ;'.
	y := CharacterSet newFrom: ' '.
	string := 'alpha beta,gamma;delta epsilon,zeta;eta' , (String with: (Character value: 0)) , 'nul,theta'.
	stop := false.
	errors := OrderedCollection new.
	toggler := [
	           [ stop ] whileFalse: [
		           (x includes: $,)
			           ifTrue: [ x remove: $, ]
			           ifFalse: [ x add: $, ].
		           (Delay forMilliseconds: 1) wait ] ] forkAt: Processor userInterruptPriority.
	answers := self pharo: [ {
			           (string substrings: (CharacterSet newFrom: ' ;')).
			           (string substrings: (CharacterSet newFrom: ' ;,')) } ].
	deadline := Time millisecondClockValue + 400.
	count := 0.
	[
	[ Time millisecondClockValue < deadline ] whileTrue: [
		string substrings: y.
		[
		| answer |
		answer := string substrings: x.
		(answers includes: answer) ifFalse: [ errors add: answer ] ]
			on: Error
			do: [ :error | errors add: error class ].
		(count := count + 1) \\ 16 = 0 ifTrue: [ self assertKeptMapsAgree ] ] ] ensure: [ stop := true ].
	"the toggler ends at its next wake-up: wait for it (up to 5 s, the WebAssembly VM's delays can be late) before the answers that need the set unchanged"
	deadline := Time millisecondClockValue + 5000.
	[ toggler isTerminated or: [ Time millisecondClockValue > deadline ] ] whileFalse: [ (Delay forMilliseconds: 5) wait ].
	self assert: errors asArray equals: #(  ).
	self assertKeptMapsAgree.
	3 timesRepeat: [ self assert: (string substrings: x) equals: (self pharo: [ string substrings: x ]) ].
	self assert: toggler isTerminated
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testCharacterSetsSpeed [
	"Two sets in turn, six sets in turn, and a new set per call (as CharacterSet class>>#separators answers), on lines of 20 to 30 characters: the override is not slower than Pharo's code (the fastest of 7 rounds of 2000 calls each way); twelve sets in turn, more than the kept maps, take at most 1.2 times Pharo's time (without the count of misses, 1.4 to 1.9 times). With one kept set it was 4 to 8 times slower: each other set was read again, 5 us on Cog; with 4 kept sets, six in turn took 1.3 to 1.5 times Pharo's time: each call copied a map and left the split to Pharo's code"

	| lines a b six twelve fresh time |
	VMPrimitiveOverrides hasStrtok ifFalse: [ ^ self skip: 'The VM has no UtilsPlugin' ].
	lines := (1 to: 2000) collect: [ :each | 'the ' , each printString , ' quick,brown fox' ].
	a := CharacterSet newFrom: ' ,'.
	b := CharacterSet newFrom: ' ;'.
	six := (1 to: 6) collect: [ :each | CharacterSet newFrom: (String with: $  with: (', ;:./' at: each)) ].
	twelve := (1 to: 12) collect: [ :each | CharacterSet newFrom: (String with: $  with: (', ;:./-+*=_|' at: each)) ].
	fresh := (1 to: 2000) collect: [ :each | CharacterSet separators ].
	time := [ :block |
	        | best |
	        best := SmallInteger maxVal.
	        7 timesRepeat: [
		        | t |
		        t := Time microsecondClockValue.
		        block value.
		        best := best min: Time microsecondClockValue - t ].
	        best ].
	{
		[ lines doWithIndex: [ :line :index | line substrings: (index odd ifTrue: [ a ] ifFalse: [ b ]) ] ].
		[ lines doWithIndex: [ :line :index | line substrings: (six at: index \\ 6 + 1) ] ].
		[ lines with: fresh do: [ :line :set | line substrings: set ] ] } do: [ :block |
		| override pharo |
		block value.
		override := time value: block.
		pharo := self pharo: [ time value: block ].
		self assert: override <= pharo description: [ 'override ' , override printString , ' us, Pharo ' , pharo printString , ' us' ] ].
	[ lines doWithIndex: [ :line :index | line substrings: (twelve at: index \\ 12 + 1) ] ] in: [ :block |
		| override pharo |
		block value.
		override := time value: block.
		pharo := self pharo: [ time value: block ].
		self assert: override <= (pharo * 1.2) description: [ 'twelve sets: override ' , override printString , ' us, Pharo ' , pharo printString , ' us' ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testOverrideIsPresent [

	self assert: (String >> #substrings:) package name equals: 'VM-Plugins-Primitives-Overrides'.
	"the methods that Pharo's code sends to the receivers and separators the primitive takes are those whose answers it computes"
	{ ByteString. ByteSymbol } do: [ :class |
		self assert: (class lookupSelector: #copyFrom:to:) methodClass equals: SequenceableCollection.
		self assert: (class lookupSelector: #includes:) methodClass equals: SequenceableCollection.
		self assert: (class lookupSelector: #indexOf:) methodClass equals: String ].
	self assert: (CharacterSet lookupSelector: #includes:) methodClass equals: CharacterSet.
	self assert: (String lookupSelector: #substrings) methodClass equals: String.
	self assert: ((String >> #substrings) messages includes: #substrings:)
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testRandomStrings [
	"Random ByteStrings and ByteSymbols split by random ByteStrings, ByteSymbols, CharacterSets and Sets of the characters they hold"

	300 timesRepeat: [
		| string strings separators |
		string := self randomStringOf: (random nextInteger: 60) - 1.
		strings := { string. string asSymbol }.
		separators := self randomStringOf: (random nextInteger: 5) - 1.
		self assertSubstringsOf: strings by: separators.
		separators isEmpty ifFalse: [ self assertSubstringsOf: strings by: separators asSymbol ].
		self assertSubstringsOf: strings by: (CharacterSet newFrom: separators).
		self assertSubstringsOf: strings by: (Set withAll: separators) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstrings [
	"#substrings, by CSSeparators"

	self receivers do: [ :each |
		| answer pharo |
		answer := [ each substrings ] on: Error do: [ :error | error class ].
		pharo := self pharo: [ [ each substrings ] on: Error do: [ :error | error class ] ].
		self assert: answer class equals: pharo class.
		self assert: answer equals: pharo.
		answer isArray ifTrue: [
			answer with: pharo do: [ :a :b | self assert: a class equals: b class ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstringsAnswered [

	| receivers |
	receivers := self receivers.
	self separatorsAnswered do: [ :separators |
		self assertSubstringsOf: receivers by: separators ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstringsOfPharo [

	| receivers |
	receivers := self receivers.
	self separatorsOfPharo do: [ :separators |
		self assertSubstringsOf: receivers by: separators ]
]
