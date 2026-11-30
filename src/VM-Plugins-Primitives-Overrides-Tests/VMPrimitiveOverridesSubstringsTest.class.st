"
I check the override of `String>>#substrings:` (package `VM-Plugins-Primitives-Overrides-Strings`, also behind `#substrings`): for every receiver and separators of mine the answer is what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`: the same class of the answer (an Array), the same pieces, each of the same class and new (not the receiver itself), or the same class of error. My receivers: ByteStrings and ByteSymbols, random ones of 0 to 40 characters drawn from separators, letters, NUL, DEL and characters from 128 to 255, and those that Pharo's code answers: WideStrings, WideSymbols and instances of a subclass of ByteString (`VMPrimitiveOverridesByteString`, whose pieces are of its class). My separators: ByteStrings (empty, repeated characters, NUL, characters above 127), ByteSymbols, CharacterSets (`CSSeparators`, made from strings, empty, all 256), Arrays of Characters below 256 (empty, repeated, NUL), and those that only Pharo's code answers: WideStrings, WideCharacterSets, a subclass of CharacterSet (`VMPrimitiveOverridesCharacterSet`, whose `includes:` is not its map), Arrays with an Integer or a Character above 255, Sets of Characters, Intervals, ByteArrays (whose `includes:` of a Character is false), a single Character (`includes:` not understood), nil.

The comparisons run four ways on every VM (`configurations`, the switches of `VMPrimitiveStringOverrides minimums:`): every CharacterSet by the UtilsPlugin from 1 character on, with a set without kept bytes split by `substringsByMap:` or by `substringsByIncludes:`; every CharacterSet by `substringsByIncludes:`; and the values of the VM. `testSubstringsByIncludes` compares `substringsByIncludes:` alone with Pharo's code for all my receivers and separators (errors too). `testKeptMaps` checks the slots of the CharacterSets (a set alone at its first call, its bytes read from a copy at its second, a changed map, the second slot, eviction), `testCharacterSetChanged` sets changed between calls, `testCharacterSetChangedByAnotherProcess` a set changed by a process of a higher priority while the override reads it, `testChunks` receivers longer than 65,536 characters, split in parts, `testChunksChangedByAnotherProcess` the separators or the receiver changed by such a process during a split in parts, `testFailedArray` the last Array of other elements, `testSlotsEmptied` the slots emptied at a save, a start and by `hidden:`, `testCharacterSetsSpeed` kept and new sets against Pharo's time, `testShortReceiversSpeed` receivers of 0 to 5 characters of every kind against Pharo's time, `testEmptyReceivers` a new empty Array for an empty receiver, `testSwitch` the global variable that the override reads. Without the UtilsPlugin the override runs Pharo's code (`VMPrimitiveStringOverrides minimums` is nil), and the tests of the fast paths skip.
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
	"each of strings substrings: separators answers what Pharo's code answers, in each of #configurations, from emptied slots: the first string meets the set for the first time, the second for the second time, the others find its bytes"

	| pharo |
	pharo := self pharo: [ strings collect: [ :each | self outcomeOf: each by: separators ] ].
	self configurations do: [ :configuration |
		| outcomes |
		outcomes := self with: configuration do: [ strings collect: [ :each | self outcomeOf: each by: separators ] ].
		outcomes with: pharo do: [ :outcome :expected | self assert: outcome equals: expected ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> configurations [
	"The switches (VMPrimitiveStringOverrides class>>#minimums) of my comparisons: every CharacterSet by the UtilsPlugin from 1 character on, and a set without kept bytes split by substringsByMap: from 1 character on, or by substringsByIncludes:; every CharacterSet by substringsByIncludes:; the values of the VM. { nil } when the override runs Pharo's code"

	| minimums |
	minimums := VMPrimitiveStringOverrides minimums.
	minimums ifNil: [ ^ #( nil ) ].
	^ {
		  #( 1 1 1 ).
		  #( 1 1 nil ).
		  #( 1000000 1000000 nil ).
		  minimums }
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> with: configuration do: aBlock [
	"aBlock's value with the switch of configuration (minimums), from emptied slots; the values of the VM afterwards"

	VMPrimitiveStringOverrides clearMaps.
	VMPrimitiveStringOverrides minimums: (configuration ifNil: [ #( nil nil nil ) ]).
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: false ]
]

{ #category : 'running' }
VMPrimitiveOverridesSubstringsTest >> defaultTimeLimit [
	"The WebAssembly VM runs the comparisons of Pharo's code in about 15 s"

	^ 90 seconds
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
VMPrimitiveOverridesSubstringsTest >> assertTimeOf: aBlock by: time atMost: factor [
	"The time of aBlock (time value: aBlock) with the override is at most factor times its time with Pharo's code, in one of 3 attempts: another process of the machine can slow one of them"

	| override pharo |
	3 timesRepeat: [
		override := time value: aBlock.
		pharo := self pharo: [ time value: aBlock ].
		override <= (pharo * factor) ifTrue: [ ^ self ] ].
	self fail: 'override ' , override printString , ' us, Pharo ' , pharo printString , ' us, at most ' , factor printString , ' times'
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> failedArray [

	^ VMPrimitiveStringOverrides classPool at: #FailedArray
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> slots [

	^ VMPrimitiveStringOverrides classPool at: #SeparatorMaps
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> slotsOf: aCharacterSet [
	"The first and the second slot of aCharacterSet, from its identity hash"

	| hash |
	hash := aCharacterSet basicIdentityHash.
	^ {
		  ((hash bitAnd: 15) + 1).
		  (((hash bitShift: -4) bitAnd: 15) + 1) }
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> assertSlotsAgree [
	"The bytes of each entry are those of the copy beside them"

	self slots do: [ :entry |
		entry class == Array ifTrue: [
			self assert: (entry at: 3) equals: ((0 to: 255) select: [ :each | ((entry at: 2) at: each + 1) ~= 0 ]) asByteArray ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> pharo: aBlock [

	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: false ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> skipWithoutPlugin [

	VMPrimitiveStringOverrides hasStrtok ifFalse: [ self skip: 'The VM has no UtilsPlugin' ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSubstringsTest >> is: answer aSplitOf: pieces joinedBy: commas [
	"Whether answer is a split of a string whose split without commas is pieces, each comma taken as a separator or not: the answer of Pharo's code whatever the set holds for each comma when includes: reads it. The commas of that string are each between two characters that are neither commas nor separators, so that each of pieces is the pieces of answer, in order, joined by commas"

	| index |
	index := 0.
	pieces do: [ :piece |
		| joined |
		(index := index + 1) > answer size ifTrue: [ ^ false ].
		joined := answer at: index.
		[ joined size < piece size ] whileTrue: [
			(index := index + 1) > answer size ifTrue: [ ^ false ].
			joined := joined , commas , (answer at: index) ].
		joined = piece ifFalse: [ ^ false ] ].
	^ index = answer size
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
	"Separators for which the UtilsPlugin answers: ByteStrings, ByteSymbols, CharacterSets and Arrays of Characters below 256"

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
		  full.
		  #( $, $  ).
		  #( $, $, ).
		  #(  ).
		  { (Character value: 0) }.
		  {
			  (Character value: 255).
			  (Character value: 128).
			  Character tab } }
]

{ #category : 'data' }
VMPrimitiveOverridesSubstringsTest >> separatorsOfPharo [
	"Separators that only Pharo's code answers"

	^ {
		  ',' asWideString.
		  (WideString with: $, with: (Character value: 300)).
		  (WideCharacterSet newFrom: ', ').
		  { $,. 44 }.
		  { (Character value: 300) }.
		  {
			  $,.
			  (Character value: 300) }.
		  { $,. ',' }.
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
	VMPrimitiveOverrides hidden: false
]

{ #category : 'running' }
VMPrimitiveOverridesSubstringsTest >> tearDown [

	VMPrimitiveOverrides hidden: false.
	super tearDown
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testChunksChangedByAnotherProcess [
	"A process of a higher priority changes, every millisecond, either the separators (a ByteString, between ' ' and 'q') or every fourth character of the receiver (between a space and $x) while this one splits the receiver in parts of 4 characters (chunksOf:byBytes:size:, as the override does above 65,536 characters): each answer that is not nil is one that Pharo's code can give, a split whose pieces each have 4k - 1 characters (runs of 'xxx' joined by the spaces read as non-separators). The two failures this catches: the separators read again by each part (a piece that ends at a space, of 4k characters), and a part that is copied after another process made its last character a non-separator (the same)"

	| string separators toggler stop deadline count answers wrong |
	self skipWithoutPlugin.
	#( #separators #receiver ) do: [ :changed |
		string := (String new: 1000 streamContents: [ :stream | 250 timesRepeat: [ stream nextPutAll: 'xxx ' ] ]) allButLast.
		separators := String with: $ .
		stop := false.
		toggler := [
		           [ stop ] whileFalse: [
			           changed == #separators
				           ifTrue: [ separators at: 1 put: ((separators at: 1) = $  ifTrue: [ $q ] ifFalse: [ $  ]) ]
				           ifFalse: [
					           | character |
					           character := (string at: 4) = $  ifTrue: [ $x ] ifFalse: [ $  ].
					           4 to: string size by: 4 do: [ :index | string at: index put: character ] ].
			           (Delay forMilliseconds: 1) wait ] ] forkAt: Processor userInterruptPriority.
		deadline := Time millisecondClockValue + 300.
		count := 0.
		answers := 0.
		wrong := OrderedCollection new.
		[
		[ Time millisecondClockValue < deadline ] whileTrue: [
			(VMPrimitiveStringOverrides chunksOf: string byBytes: separators size: 4) ifNotNil: [ :pieces |
				answers := answers + 1.
				(pieces allSatisfy: [ :piece | piece size \\ 4 = 3 ]) ifFalse: [ wrong add: pieces ] ].
			count := count + 1 ] ] ensure: [ stop := true ].
		deadline := Time millisecondClockValue + 5000.
		[ toggler isTerminated or: [ Time millisecondClockValue > deadline ] ] whileFalse: [ (Delay forMilliseconds: 5) wait ].
		self assert: wrong asArray equals: #(  ).
		self assert: answers > 0 ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testFailedArray [
	"An Array with an element that is not a Character below 256 answers nil and is kept as the last such Array; sent again it answers nil at once, even once its elements are all such Characters (the override then answers by substringsByIncludes:, Pharo's answer); another Array is read"

	| array pharo |
	self skipWithoutPlugin.
	pharo := self pharo: [ 'a,b;c' substrings: { $,. $; } ].
	self assert: pharo equals: #( 'a' 'b' 'c' ).
	VMPrimitiveStringOverrides clearMaps.
	array := { $,. 44 }.
	self assert: (VMPrimitiveStringOverrides substringsOf: 'a,b' byArray: array) isNil.
	self assert: self failedArray identicalTo: array.
	array at: 2 put: $;.
	self assert: (VMPrimitiveStringOverrides substringsOf: 'a,b;c' byArray: array) isNil.
	self assert: ('a,b;c' substrings: array) equals: pharo.
	self assert: self failedArray identicalTo: array.
	self assert: (VMPrimitiveStringOverrides substringsOf: 'a,b;c' byArray: array copy) equals: pharo.
	self assert: self failedArray identicalTo: array
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testShortReceiversSpeed [
	"Receivers of 1 to 5 characters (the fastest of 7 rounds of 2000 calls each way), which the override splits by substringsByIncludes: below the smallest sizes, by an empty receiver's Array new, or by the UtilsPlugin: by CSSeparators, another CharacterSet, a ByteString, an Array of one Character, an Array of other elements (a literal) and a Set, a WideString receiver: none is slower than Pharo's code by more than 2% (in one of 3 attempts). Before, those left to Pharo's code paid the comparisons of the override (1.05 to 1.26 times its time)"

	| words set wide time |
	self skipWithoutPlugin.
	words := (1 to: 2000) collect: [ :each | #( 'a' 'ab' 'a b' 'x' '' 'ab cd' ) at: each \\ 6 + 1 ].
	wide := words collect: [ :each | each asWideString ].
	set := CharacterSet newFrom: ' ,'.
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
		[ words do: [ :each | each substrings ] ].
		[ words do: [ :each | each substrings: set ] ].
		[ words do: [ :each | each substrings: ',' ] ].
		[ words do: [ :each | each substrings: #( $, ) ] ].
		[ words do: [ :each | each substrings: #( ' ' 44 ) ] ].
		[ words do: [ :each | each substrings: (Set with: $ ) ] ].
		[ wide do: [ :each | each substrings: ',' ] ] } do: [ :block |
		block value.
		self assertTimeOf: block by: time atMost: 1.02 ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstringsByIncludes [
	"substringsByIncludes: answers what Pharo's code answers (outcomeOf:by:, errors too) for every receiver and separators of mine, those that only Pharo's code answers among them, and for random strings, with pieces of more than 10 (its Array grows)"

	| receivers check |
	receivers := self receivers , { 'a b c d e f g h i j k l m n o p q r s t u v w x y z'. 'a b c d e f g h i j k l m n o p q r s t u v w x y z' asWideString }.
	check := [ :strings :separators |
	         strings do: [ :each |
		         self
			         assert: ([
				          | answer |
				          answer := each substringsByIncludes: separators.
				          {
					          #value.
					          answer class.
					          (answer asArray collect: [ :piece | {
							            piece class.
							            piece.
							            (piece == each) } ]) } ]
					          on: Error
					          do: [ :error | {
							          #error.
							          error class } ])
			         equals: (self pharo: [ self outcomeOf: each by: separators ]) ] ].
	self separatorsAnswered , self separatorsOfPharo do: [ :separators | check value: receivers value: separators ].
	100 timesRepeat: [
		| string separators |
		string := self randomStringOf: (random nextInteger: 60) - 1.
		separators := self randomStringOf: (random nextInteger: 5) - 1.
		check value: { string. string asSymbol. string asWideString } value: separators.
		check value: { string } value: (CharacterSet newFrom: separators).
		check value: { string } value: separators asArray ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testCharacterSetChanged [
	"A CharacterSet changed since the last call, or another one with the same characters, is read again, in each configuration"

	self configurations do: [ :configuration |
		self with: configuration do: [
			| set other |
			set := CharacterSet newFrom: ','.
			self assert: ('a,b;c' substrings: set) equals: #( 'a' 'b;c' ).
			self assert: ('a,b;c' substrings: set) equals: #( 'a' 'b;c' ).
			set add: $;.
			self assert: ('a,b;c' substrings: set) equals: #( 'a' 'b' 'c' ).
			self assert: ('a,b;c' substrings: set) equals: #( 'a' 'b' 'c' ).
			set remove: $,.
			self assert: ('a,b;c' substrings: set) equals: #( 'a,b' 'c' ).
			other := CharacterSet newFrom: ';'.
			self assert: ('a,b;c' substrings: other) equals: #( 'a,b' 'c' ).
			other add: $b.
			self assert: ('a,b;c' substrings: other) equals: #( 'a,' 'c' ).
			self assert: ('a,b;c' substrings: other) equals: #( 'a,' 'c' ).
			self assert: ('a,b;c' substrings: set) equals: #( 'a,b' 'c' ).
			self assertSlotsAgree ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testCharacterSetChangedByAnotherProcess [
	"A process of a higher priority adds and removes $, in a set every millisecond, while this one splits a string by it, after a split by another set: no error, each answer one that Pharo's code can give (each comma of the string taken as a separator or not: Pharo's code reads the set once for each character, and gives such mixed answers itself, about 50 in 400 ms), the kept bytes agree with the copies kept beside them, and once the changes stop the answer is Pharo's"

	| x y string stop toggler errors deadline count pieces |
	self skipWithoutPlugin.
	x := CharacterSet newFrom: ' ;'.
	y := CharacterSet newFrom: ' '.
	string := 'alpha beta,gamma;delta epsilon,zeta;eta' , (String with: (Character value: 0)) , 'nul,theta'.
	pieces := self pharo: [ string substrings: (CharacterSet newFrom: ' ;') ].
	self assert: pieces size equals: 5.
	self configurations do: [ :configuration |
		self with: configuration do: [
			stop := false.
			errors := OrderedCollection new.
			toggler := [
			           [ stop ] whileFalse: [
				           (x includes: $,)
					           ifTrue: [ x remove: $, ]
					           ifFalse: [ x add: $, ].
				           (Delay forMilliseconds: 1) wait ] ] forkAt: Processor userInterruptPriority.
			deadline := Time millisecondClockValue + 150.
			count := 0.
			[
			[ Time millisecondClockValue < deadline ] whileTrue: [
				string substrings: y.
				[
				| answer |
				answer := string substrings: x.
				(self is: answer aSplitOf: pieces joinedBy: ',') ifFalse: [ errors add: answer ] ]
					on: Error
					do: [ :error | errors add: error class ].
				(count := count + 1) \\ 16 = 0 ifTrue: [ self assertSlotsAgree ] ] ] ensure: [ stop := true ].
			"the toggler ends at its next wake-up: wait for it (up to 5 s, the WebAssembly VM's delays can be late) before the answers that need the set unchanged"
			deadline := Time millisecondClockValue + 5000.
			[ toggler isTerminated or: [ Time millisecondClockValue > deadline ] ] whileFalse: [ (Delay forMilliseconds: 5) wait ].
			self assert: toggler isTerminated.
			self assert: errors asArray equals: #(  ).
			self assertSlotsAgree.
			3 timesRepeat: [ self assert: (string substrings: x) equals: (self pharo: [ string substrings: x ]) ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testCharacterSetsSpeed [
	"On lines of 20 to 30 characters (the fastest of 7 rounds of 2000 calls each way): #substrings (CSSeparators, kept) is faster than Pharo's code; two and six other sets in turn (kept on the interpreter, substringsByIncludes: on Cog, 0.97 to 0.99 times Pharo's time) are not slower, within 5% on Cog; twenty sets in turn sharing the 16 slots, a new set per call with the same map (as CharacterSet class>>#separators answers) and one with a map of its own (not kept: substringsByMap: on the interpreter, substringsByIncludes: on Cog) take at most 1.05 times Pharo's time. With 8 kept maps scanned in turn and equal maps looked for, a new map per call took 1.8 to 2 times Pharo's time"

	| lines a b six twenty fresh unique time kept |
	self skipWithoutPlugin.
	lines := (1 to: 2000) collect: [ :each | 'the ' , each printString , ' quick,brown fox' ].
	a := CharacterSet newFrom: ' ,'.
	b := CharacterSet newFrom: ' ;'.
	six := (1 to: 6) collect: [ :each | CharacterSet newFrom: (String with: $  with: (', ;:./' at: each)) ].
	twenty := (1 to: 20) collect: [ :each | CharacterSet newFrom: (String with: $  with: (Character value: 33 + each)) ].
	fresh := (1 to: 2000) collect: [ :each | CharacterSet separators ].
	unique := (1 to: 2000) collect: [ :each | CharacterSet newFrom: (String with: $  with: (Character value: each \\ 200 + 40) with: (Character value: each // 200 + 40)) ].
	kept := Smalltalk vm isRunningCogit
		        ifTrue: [ 1.05 ]
		        ifFalse: [ 1 ].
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
		(0.9 -> [ lines do: [ :line | line substrings ] ]).
		(kept -> [ lines doWithIndex: [ :line :index | line substrings: (index odd ifTrue: [ a ] ifFalse: [ b ]) ] ]).
		(kept -> [ lines doWithIndex: [ :line :index | line substrings: (six at: index \\ 6 + 1) ] ]).
		(1.05 -> [ lines doWithIndex: [ :line :index | line substrings: (twenty at: index \\ 20 + 1) ] ]).
		(1.05 -> [ lines with: fresh do: [ :line :set | line substrings: set ] ]).
		(1.05 -> [ lines with: unique do: [ :line :set | line substrings: set ] ]) } do: [ :each |
		each value value.
		self assertTimeOf: each value by: time atMost: each key ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testChunks [
	"A receiver longer than the chunk size is split in parts that end at a separator, with the answer of one call of the primitive: for every part size from 1 to 9 on random strings, and for the override, on receivers around 65,536 characters and of 200,000, with Pharo's answer (a set's second call reads its kept bytes)"

	| pharo |
	self skipWithoutPlugin.
	200 timesRepeat: [
		| string delimiters whole |
		string := self randomStringOf: (random nextInteger: 60) - 1.
		delimiters := self randomStringOf: (random nextInteger: 4) - 1.
		whole := string primSplitBytesBy: delimiters inclusive: false.
		1 to: 9 do: [ :size | self assert: (VMPrimitiveStringOverrides chunksOf: string byBytes: delimiters size: size) equals: whole ].
		self assert: (VMPrimitiveStringOverrides chunksOf: string asSymbol byBytes: delimiters size: 3) equals: (string asSymbol primSplitBytesBy: delimiters inclusive: false) ].
	self assert: (VMPrimitiveStringOverrides chunksOf: 'abc' byBytes: '' size: 1) equals: #( 'abc' ).
	self assert: (VMPrimitiveStringOverrides chunksOf: 'abc' byBytes: 'abc' size: 1) equals: #(  ).
	{
		(String new: 65536 withAll: $a).
		((String new: 65535 withAll: $a) , ',b').
		((String new: 65536 withAll: $a) , ',b').
		((String new: 65537 withAll: $a) , ',b').
		(String new: 100000 withAll: $,).
		((String new: 200000 withAll: $a) copyReplaceAll: 'aaaaaaa' with: 'aaa,a a').
		(String new: 200000 streamContents: [ :stream | 200000 timesRepeat: [ stream nextPut: (', ab' at: (random nextInteger: 4)) ] ]) } do: [ :string |
		| set |
		set := CharacterSet newFrom: ', '.
		pharo := self pharo: [ {
				         (string substrings: ',').
				         (string substrings: ', ').
				         (string substrings: set).
				         (string substrings: #( $, )) } ].
		self configurations do: [ :configuration |
			self with: configuration do: [
				2 timesRepeat: [
					self assert: {
							(string substrings: ',').
							(string substrings: ', ').
							(string substrings: set).
							(string substrings: #( $, )) } equals: pharo ] ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testEmptyReceivers [
	"An empty receiver answers a new empty Array, as Pharo's code (its stream's contents), on both paths"

	| answers |
	answers := OrderedCollection new.
	#( true false ) do: [ :hidden |
		VMPrimitiveOverrides hidden: hidden.
		{ ''. #''. (VMPrimitiveOverridesByteString new: 0). '' asWideString } do: [ :each |
			{ ','. #','. (String classPool at: #CSSeparators). (CharacterSet newFrom: ',;'). #( $, ). (Set with: $,). nil } do: [ :separators |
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
VMPrimitiveOverridesSubstringsTest >> testFastPath [
	"With the UtilsPlugin the switch is the smallest size of this VM, unless hidden; the primitive answers"

	self skipWithoutPlugin.
	self assert: VMPrimitiveStringOverrides minimums equals: VMPrimitiveStringOverrides minimumsOfThisVM.
	self assert: VMPrimitiveStringOverrides minimumsOfThisVM equals: (Smalltalk vm isRunningCogit
			 ifTrue: [ #( 8 nil nil ) ]
			 ifFalse: [ #( 4 8 12 ) ]).
	self assert: (self pharo: [ VMPrimitiveStringOverrides minimums ]) isNil.
	self assert: VMPrimitiveStringOverrides minimums equals: VMPrimitiveStringOverrides minimumsOfThisVM.
	self assert: ('a,b' primSplitBytesBy: ',' inclusive: false) equals: #( 'a' 'b' ).
	self assert: (#'a,b' primSplitBytesBy: #',' inclusive: false) equals: #( 'a' 'b' ).
	self assert: ('' primSplitBytesBy: ',' inclusive: false) equals: #(  ).
	self assert: ('a,b' asWideString primSplitBytesBy: ',' inclusive: false) isNil.
	self assert: (VMPrimitiveStringOverrides substringsOf: 'a b' byCharacterSet: (CharacterSet newFrom: ' ') from: nil) equals: #( 'a' 'b' ).
	self assert: (VMPrimitiveStringOverrides substringsOf: 'a b c d e' byCharacterSet: (CharacterSet newFrom: ' ') from: 1) equals: #( 'a' 'b' 'c' 'd' 'e' ).
	self assert: (VMPrimitiveStringOverrides substringsOf: 'a b' byArray: #( $  )) equals: #( 'a' 'b' ).
	self assert: (VMPrimitiveStringOverrides substringsOf: 'a b' byArray: { $ . 32 }) isNil.
	self assert: (VMPrimitiveStringOverrides bytesOfCharacters: { $a. (Character value: 0). $a }) equals: (String with: $a with: (Character value: 0) with: $a).
	self assert: (VMPrimitiveStringOverrides bytesOfCharacters: { (Character value: 256) }) isNil.
	self assert: (VMPrimitiveStringOverrides bytesOfMap: (CharacterSet newFrom: ', ') byteArrayMap) equals: #[ 32 44 ].
	self assert: (VMPrimitiveStringOverrides bytesOfMap: (ByteArray new: 256 withAll: 1)) equals: (0 to: 255) asByteArray.
	self assert: (VMPrimitiveStringOverrides bytesOfMap: (ByteArray new: 256)) equals: #[  ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testKeptMaps [
	"A set's first call leaves it alone in its first slot and answers nil; its second copies its map and reads the bytes from the copy; then the bytes are found as long as the map equals the copy; a changed map puts the set back alone. A new set with the same characters is a set of its own. A second set whose first slot holds kept bytes goes into its second slot; a third whose two slots hold kept bytes takes the first"

	| a map first entry fresh sets one two three |
	self skipWithoutPlugin.
	VMPrimitiveStringOverrides clearMaps.
	a := CharacterSet newFrom: ',;'.
	map := a byteArrayMap.
	self assert: (VMPrimitiveStringOverrides bytesOf: a map: map) isNil.
	self assert: (self slots at: (self slotsOf: a) first) identicalTo: a.
	first := VMPrimitiveStringOverrides bytesOf: a map: map.
	self assert: first equals: #[ 44 59 ].
	entry := self slots at: (self slotsOf: a) first.
	self assert: entry class identicalTo: Array.
	self assert: entry first identicalTo: a.
	self deny: entry second identicalTo: map.
	self assert: entry second equals: map.
	self assert: entry third identicalTo: first.
	3 timesRepeat: [ self assert: (VMPrimitiveStringOverrides bytesOf: a map: map) identicalTo: first ].
	"a changed set"
	a add: $..
	self assert: (VMPrimitiveStringOverrides bytesOf: a map: map) isNil.
	self assert: (self slots at: (self slotsOf: a) first) identicalTo: a.
	self assert: (VMPrimitiveStringOverrides bytesOf: a map: map) equals: #[ 44 46 59 ].
	self assert: (self slots select: [ :each | each == a or: [ each class == Array and: [ each first == a ] ] ]) size equals: 1.
	"a new set with the same characters: a set of its own"
	fresh := CharacterSet newFrom: ',;.'.
	self assert: (VMPrimitiveStringOverrides bytesOf: fresh map: fresh byteArrayMap) isNil.
	self assertSlotsAgree.
	"two slots: sets of the same first slot, the second ones different, then a third set of these two slots"
	VMPrimitiveStringOverrides clearMaps.
	sets := (1 to: 6000) collect: [ :each | CharacterSet newFrom: ',' ].
	one := sets first.
	two := sets detect: [ :each | (self slotsOf: each) first = (self slotsOf: one) first and: [ (self slotsOf: each) second ~= (self slotsOf: one) first and: [ (self slotsOf: each) second ~= (self slotsOf: one) second ] ] ] ifNone: [ nil ].
	self assert: two notNil.
	three := sets detect: [ :each | (self slotsOf: each) = (self slotsOf: two) and: [ each ~~ two ] ] ifNone: [ nil ].
	2 timesRepeat: [ VMPrimitiveStringOverrides bytesOf: one map: one byteArrayMap ].
	self assert: (VMPrimitiveStringOverrides bytesOf: two map: two byteArrayMap) isNil.
	self assert: (self slots at: (self slotsOf: two) second) identicalTo: two.
	self assert: (VMPrimitiveStringOverrides bytesOf: two map: two byteArrayMap) equals: #[ 44 ].
	self assert: (VMPrimitiveStringOverrides bytesOf: one map: one byteArrayMap) equals: #[ 44 ].
	self assert: (VMPrimitiveStringOverrides bytesOf: two map: two byteArrayMap) equals: #[ 44 ].
	self assert: three notNil.
	self assert: (VMPrimitiveStringOverrides bytesOf: three map: three byteArrayMap) isNil.
	self assert: (self slots at: (self slotsOf: three) first) identicalTo: three.
	self assert: (VMPrimitiveStringOverrides bytesOf: one map: one byteArrayMap) isNil.
	self assert: (VMPrimitiveStringOverrides bytesOf: two map: two byteArrayMap) equals: #[ 44 ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testOverrideIsPresent [

	self assert: (String >> #substrings:) package name equals: 'VM-Plugins-Primitives-Overrides-Strings'.
	"the methods that Pharo's code sends to the receivers and separators the primitive takes are those whose answers it computes"
	{ ByteString. ByteSymbol } do: [ :class |
		self assert: (class lookupSelector: #copyFrom:to:) methodClass equals: SequenceableCollection.
		self assert: (class lookupSelector: #includes:) methodClass equals: SequenceableCollection.
		self assert: (class lookupSelector: #indexOf:) methodClass equals: String ].
	self assert: (Array lookupSelector: #includes:) methodClass equals: SequenceableCollection.
	self assert: (Array lookupSelector: #indexOf:) methodClass equals: SequenceableCollection.
	self assert: (Array lookupSelector: #indexOf:startingAt:ifAbsent:) methodClass equals: SequenceableCollection.
	self assert: (Character lookupSelector: #=) methodClass equals: Character.
	self assert: (CharacterSet lookupSelector: #includes:) methodClass equals: CharacterSet.
	self assert: (String lookupSelector: #substrings) methodClass equals: String.
	self assert: ((String >> #substrings) messages includes: #substrings:)
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testRandomStrings [
	"Random ByteStrings and ByteSymbols split by random ByteStrings, ByteSymbols, CharacterSets, Arrays and Sets of the characters they hold"

	300 timesRepeat: [
		| string strings separators |
		string := self randomStringOf: (random nextInteger: 60) - 1.
		strings := { string. string asSymbol }.
		separators := self randomStringOf: (random nextInteger: 5) - 1.
		self assertSubstringsOf: strings by: separators.
		separators isEmpty ifFalse: [ self assertSubstringsOf: strings by: separators asSymbol ].
		self assertSubstringsOf: strings by: (CharacterSet newFrom: separators).
		self assertSubstringsOf: strings by: separators asArray.
		self assertSubstringsOf: strings by: (Set withAll: separators) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSlotsEmptied [
	"The slots of the CharacterSets, and the last Array of other elements, are emptied before a save, at a start and by hidden:, so that none is saved with the image"

	| set array |
	self skipWithoutPlugin.
	set := CharacterSet newFrom: ','.
	array := { $,. 44 }.
	{ [ VMPrimitiveStringOverrides shutDown: false ]. [ VMPrimitiveStringOverrides startUp: true ]. [ VMPrimitiveOverrides hidden: false ] } do: [ :block |
		2 timesRepeat: [ VMPrimitiveStringOverrides bytesOf: set map: set byteArrayMap ].
		VMPrimitiveStringOverrides substringsOf: 'a,b' byArray: array.
		self assert: (self slots anySatisfy: [ :each | each notNil ]).
		self assert: self failedArray identicalTo: array.
		block value.
		self assert: self slots size equals: 16.
		self assert: (self slots allSatisfy: [ :each | each isNil ]).
		self assert: self failedArray isNil ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstrings [
	"#substrings, by CSSeparators"

	| receivers pharo |
	receivers := self receivers.
	pharo := self pharo: [ receivers collect: [ :each | self outcomeOf: each by: (String classPool at: #CSSeparators) ] ].
	self configurations do: [ :configuration |
		self with: configuration do: [
			receivers with: pharo do: [ :each :expected |
				| answer |
				answer := [ each substrings ] on: Error do: [ :error | error class ].
				self assert: (answer isArray
						 ifTrue: [ {
								 #value.
								 answer class.
								 (answer collect: [ :piece | {
										  piece class.
										  piece.
										  (piece == each) } ]) } ]
						 ifFalse: [ {
								 #error.
								 answer } ])
					equals: expected ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstringsAnswered [

	| receivers |
	receivers := self receivers.
	self separatorsAnswered do: [ :separators |
		self assertSubstringsOf: receivers by: separators ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstringsByMap [
	"substringsByMap: answers Pharo's split by the CharacterSet of the map, for random strings and sets, on every VM"

	300 timesRepeat: [
		| string set |
		string := self randomStringOf: (random nextInteger: 60) - 1.
		set := CharacterSet newFrom: (self randomStringOf: (random nextInteger: 5) - 1).
		self assert: (string substringsByMap: set byteArrayMap) equals: (self pharo: [ string substrings: set ]).
		self assert: (string asSymbol substringsByMap: set byteArrayMap) equals: (self pharo: [ string asSymbol substrings: set ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstringsReadingMap [
	"substringsReadingMap: answers Pharo's split by the CharacterSet of the map, for random strings and sets, with more than 10 pieces too, on every VM"

	300 timesRepeat: [
		| string set |
		string := self randomStringOf: (random nextInteger: 60) - 1.
		set := CharacterSet newFrom: (self randomStringOf: (random nextInteger: 5) - 1).
		self assert: (string substringsReadingMap: set byteArrayMap) equals: (self pharo: [ string substrings: set ]).
		self assert: (string asSymbol substringsReadingMap: set byteArrayMap) equals: (self pharo: [ string asSymbol substrings: set ]) ].
	self
		assert: ('a b c d e f g h i j k l m n o p q r s t u v w x y z' substringsReadingMap: (CharacterSet newFrom: ' ') byteArrayMap)
		equals: ('abcdefghijklmnopqrstuvwxyz' asArray collect: [ :each | String with: each ])
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSubstringsOfPharo [

	| receivers |
	receivers := self receivers.
	self separatorsOfPharo do: [ :separators |
		self assertSubstringsOf: receivers by: separators ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSubstringsTest >> testSwitch [
	"The override reads the global variable VMPrimitiveStringOverridesMinimum: nil runs Pharo's code, which leaves the slots empty; my class's unload makes it nil, and its initialize sets it again"

	| set |
	self skipWithoutPlugin.
	set := CharacterSet newFrom: ','.
	VMPrimitiveStringOverrides clearMaps.
	Smalltalk globals at: #VMPrimitiveStringOverridesMinimum put: nil.
	[
	3 timesRepeat: [ self assert: ('abcdefghij,k' substrings: set) equals: #( 'abcdefghij' 'k' ) ].
	self assert: (self slots allSatisfy: [ :each | each isNil ]) ] ensure: [ VMPrimitiveOverrides hidden: false ].
	self assert: VMPrimitiveStringOverrides minimums notNil.
	[
	VMPrimitiveStringOverrides unload.
	self assert: VMPrimitiveStringOverrides minimums isNil.
	self assert: ('a,b' substrings: ',') equals: #( 'a' 'b' ) ] ensure: [ VMPrimitiveStringOverrides initialize ].
	self assert: VMPrimitiveStringOverrides minimums equals: VMPrimitiveStringOverrides minimumsOfThisVM.
	"each split takes its fast path again: CSSeparators everywhere, the other sets on the interpreter"
	self assert: ('abcdefghij,k' substrings: ',') equals: #( 'abcdefghij' 'k' ).
	2 timesRepeat: [ 'abcdefghij k' substrings ].
	self assert: (self slots anySatisfy: [ :each | each class == Array and: [ each first == (String classPool at: #CSSeparators) ] ]).
	2 timesRepeat: [ 'abcdefghij,k' substrings: set ].
	self assert: (self slots anySatisfy: [ :each | each class == Array and: [ each first == set ] ]) equals: Smalltalk vm isRunningCogit not
]
