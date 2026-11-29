"
I check the override of `String>>#substrings:` (also behind `#substrings`): for every receiver and separators of mine the answer is what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`: the same class of the answer (an Array), the same pieces, each of the same class and new (not the receiver itself), or the same class of error. My receivers: ByteStrings and ByteSymbols, random ones of 0 to 40 characters drawn from separators, letters, NUL, DEL and characters from 128 to 255, and those that Pharo's code answers: WideStrings, WideSymbols and instances of a subclass of ByteString (`VMPrimitiveOverridesByteString`, whose pieces are of its class). My separators: ByteStrings (empty, repeated characters, NUL, characters above 127), ByteSymbols, CharacterSets (`CSSeparators`, made from strings, empty, all 256), and those that only Pharo's code answers: WideStrings, WideCharacterSets, a subclass of CharacterSet (`VMPrimitiveOverridesCharacterSet`, whose `includes:` is not its map), Arrays and Sets of Characters, Intervals, ByteArrays (whose `includes:` of a Character is false), a single Character (`includes:` not understood), nil. `testCharacterSetChanged` checks that a CharacterSet changed between two calls is read again. Without the UtilsPlugin the override runs Pharo's code (`VMPrimitiveOverrides usesStrtok` is false), and the test of the fast path skips.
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
	"each of strings substrings: separators answers what Pharo's code answers"

	| outcomes pharo |
	outcomes := strings collect: [ :each | self outcomeOf: each by: separators ].
	pharo := self pharo: [ strings collect: [ :each | self outcomeOf: each by: separators ] ].
	outcomes with: pharo do: [ :outcome :expected |
		self assert: outcome equals: expected ]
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
	self assert: ('a b' substringsByCharacterSet: CharacterSet separators) equals: #( 'a' 'b' ).
	self assert: ('a b' substringsByCharacterSet: (String classPool at: #CSSeparators)) equals: #( 'a' 'b' ).
	self assert: ('' primSplitBytesBy: ',' inclusive: false) equals: #(  ).
	self assert: ('a,b' asWideString primSplitBytesBy: ',' inclusive: false) isNil.
	set := CharacterSet newFrom: ',;'.
	self pharo: [ self assert: ('a,b' substrings: set) equals: #( 'a' 'b' ) ].
	self deny: ((VMPrimitiveOverrides classPool at: #SeparatorBytes) ifNotNil: [ :cache | cache first == set ] ifNil: [ false ]).
	self assert: ('a,b' substrings: set) equals: #( 'a' 'b' ).
	self assert: (VMPrimitiveOverrides classPool at: #SeparatorBytes) first identicalTo: set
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
