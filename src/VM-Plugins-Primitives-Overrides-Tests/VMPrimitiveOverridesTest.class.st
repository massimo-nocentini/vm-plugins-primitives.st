"
I check the overrides of `VM-Plugins-Primitives-Overrides`: each answers what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`. The comparisons of sorting and base64 are skipped when the VM has no TimSortPlugin or SimdUTFPlugin, those of the printing and the reading of numbers without a UtilsPlugin of version 1.2 or 1.3 (`testPlugins` says which it has); the others run on any VM. `VMPrimitiveOverridesLookupTest` checks the lookups (version 1.4), `VMPrimitiveOverridesChunkTest` the reading of chunks.

Floats are compared by their bits (`comparable:`), so that -0.0 is not 0.0, and the readers of numbers by their answers, the classes of their errors, and where they leave their streams (`outcomesOfReading:`).
"
Class {
	#name : 'VMPrimitiveOverridesTest',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> answerOf: aBlock [
	"{ #value. the answer } or { #error. the class of the error }"

	^ [ { #value. aBlock value } ]
		  on: Error
		  do: [ :error | { #error. error class } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> assert: aBlock isPharos: aString [
	"aBlock, which makes and sorts or codes its own input, answers the same with the plugins as with Pharo's code, element by element identical when the answers are collections"

	| fast pharo |
	fast := self answerOf: aBlock.
	pharo := self pharo: [ self answerOf: aBlock ].
	self assert: fast first equals: pharo first.
	fast first = #error ifTrue: [ ^ self assert: fast second equals: pharo second ].
	self assert: (self sameElements: fast second as: pharo second) description: aString
]

{ #category : 'data' }
VMPrimitiveOverridesTest >> base64Inputs [
	"Encodings of random bytes, then each changed: white space inserted, a character dropped, padding dropped or inserted, a character outside the alphabet"

	| inputs |
	inputs := OrderedCollection new.
	#( '' 'QQ' 'QQ=' 'QQ==' 'QR==' 'QUI' 'QUI=' 'QUJD' 'Q' 'QQ==QQ==' '=' '==' 'QUJD==' 'QQ=A' 'QQ = =' ' QQ== ' 'QUJD
QUJD' 'QU JD' 'QUJD	' 'QQ==
' 'QQ=
=' 'QQ
' 'QUJD*' '-_-_' '+/+/' 'QQ%3D' ) do: [ :each | inputs add: each ].
	0 to: 70 do: [ :length |
		| encoded |
		encoded := (self randomBytes: length) base64Encoded.
		inputs add: encoded.
		encoded isEmpty ifFalse: [
			inputs
				add: (encoded copyWithout: $=);
				add: (encoded allButLast);
				add: (encoded copyReplaceAll: '=' with: '');
				add: ((encoded copyFrom: 1 to: encoded size // 2) , '==' , (encoded copyFrom: encoded size // 2 + 1 to: encoded size));
				add: (self insert: (String with: Character lf) into: encoded at: 4);
				add: (self insert: (String with: Character cr with: Character lf) into: encoded at: random next * encoded size // 1 + 1);
				add: (self insert: ' ' into: encoded at: random next * encoded size // 1 + 1);
				add: (self insert: '!' into: encoded at: random next * encoded size // 1 + 1);
				add: (self insert: (String with: (Character value: 200)) into: encoded at: random next * encoded size // 1 + 1);
				add: (encoded copyReplaceAll: '/' with: '_');
				add: (encoded copyReplaceAll: '+' with: '-') ] ].
	#( 57 58 100 1000 ) do: [ :length |
		inputs add: ((ZnBase64Encoder new breakLines; encode: (self randomBytes: length))) ].
	^ inputs
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> comparable: anObject [
	"anObject, or for a Float its class name and bits (-0.0, NaNs), for a ScaledDecimal its printString too, and for an Array its elements so"

	anObject isFloat ifTrue: [ ^ { #Float. anObject asIEEE64BitWord } ].
	anObject isNumber ifTrue: [ ^ { anObject class name. anObject. anObject printString } ].
	anObject class == Array ifTrue: [ ^ anObject collect: [ :each | self comparable: each ] ].
	^ anObject
]

{ #category : 'data' }
VMPrimitiveOverridesTest >> encoders [
	"The configurations of ZnBase64Encoder to compare"

	^ {
		  [ ZnBase64Encoder new ].
		  [ ZnBase64Encoder new beLenient ].
		  [ ZnBase64Encoder new whitespace: nil ].
		  [ ZnBase64Encoder new whitespace: #separator ].
		  [ ZnBase64Encoder new beLenient; whitespace: #separator ].
		  [ ZnBase64Encoder new noPadding ].
		  [ ZnBase64Encoder new noPadding; beLenient ].
		  [ ZnBase64Encoder new beForURLEncoding ].
		  [ ZnBase64Encoder new beForURLEncoding; padding: $=; beStrict ].
		  [ ZnBase64Encoder new beForURLEncoding; whitespace: #any ].
		  [ ZnBase64Encoder new breakLines ].
		  [ ZnBase64Encoder new breakLinesAt: 64 ].
		  [ ZnBase64Encoder new lineEndConvention: #lf; breakLinesAt: 8 ].
		  [ ZnBase64Encoder new lineEndConvention: #cr; breakLinesAt: 4 ].
		  [ ZnBase64Encoder new padding: $* ].
		  [ ZnBase64Encoder new standardAlphabetWith: $. and: $, ] }
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> exactDecimalOf: aFraction [
	"The decimal digits of aFraction > 0, whose denominator is a power of 2, all of them: '0.000123', '12.5', '7.0'"

	| k digits point |
	k := aFraction denominator highBit - 1.
	digits := (aFraction numerator * (5 raisedTo: k)) printString.
	k = 0 ifTrue: [ ^ digits , '.0' ].
	point := digits size - k.
	^ point <= 0
		  ifTrue: [ '0.' , (String new: point negated withAll: $0) , digits ]
		  ifFalse: [ (digits copyFrom: 1 to: point) , '.' , (digits copyFrom: point + 1 to: digits size) ]
]

{ #category : 'data' }
VMPrimitiveOverridesTest >> floatsToPrint [
	"Zeros, infinities, NaN, the bounds, powers of two and their neighbours, a tie, values i / 7.0, decimals and random bit patterns of every exponent (subnormals too), with both signs"

	| floats |
	floats := OrderedCollection new.
	floats addAll: {
			0.0. Float negativeZero. Float infinity. Float negativeInfinity. Float nan.
			Float fmin. Float fminNormalized. Float fmax. Float fminNormalized predecessor. Float fmin successor.
			1.0. 0.1. 0.5. 2.0. 10.0. 100.0. 1.0e-3. 1.0e-4. 1.0e-5. 1.0e6. 1.0e7. 123456.0. 1234567.0. 0.001234. 9.999999999999999e22. 1.0e23.
			24.3305206298828125. 5.0e-324. 4503599627370496.0. 9007199254740992.0. 9007199254740993.0. 100 factorial asFloat. 1/3.0. 2 sqrt. Float pi. Float e }.
	-1074 to: 1023 by: 7 do: [ :k |
		| f |
		f := 2.0 timesTwoPower: k - 1.
		floats add: f; add: f predecessor; add: f successor ].
	1 to: 300 do: [ :i | floats add: i / 7.0; add: i / 1000.0; add: i * 1.0e15 ].
	300 timesRepeat: [ floats add: (Float fromIEEE64Bit: self randomBits64) ].
	^ floats , (floats collect: [ :each | each negated ])
]

{ #category : 'data' }
VMPrimitiveOverridesTest >> grammarInputs [
	"Strings that NumberParser reads one way or another: Integers, exponents, Floats, the stops before a point or an exponent letter, radixes, scales, separators (Pharo 13 to 15) and errors"

	^ #( '123' '-123' '-0' '007' '12abc' '12.e5' '12.' '-12.x' '12 .5' '1e2' '1d2' '1q2' '-3e3' '1e' '1e-' '1e+5' '1E5' '1e-0' '1e2s' '1e2s2' '0e10000' '0e10001'
	     '1152921504606846975' '-1152921504606846975' '1152921504606846976' '-1152921504606846976' '115292150460684697e1' '99999999999999999999' '-99999999999999999999'
	     '1.5' '-1.5' '1.5e2' '1.5d2' '1.5q-2' '1.5e' '1.5e-' '1.5ex' '1.5e+5' '1.5E5' '1.5e2s2' '1.5es' '1.5.5' '0.1' '-0.0' '0.0' '-0.000e5' '0.0e99999' '1.0e10000' '1.0e10001'
	     '2.2250738585072014e-308' '2.2250738585072011e-308' '1.7976931348623157e308' '1.7976931348623158e308' '1.7976931348623159e308' '1.0e309'
	     '4.9e-324' '2.4703282292062327e-324' '2.4703282292062328e-324' '1.0e-400' '1.0e400' '-1.0e400' '9007199254740993.0' '9007199254740993.00000000000000000001'
	     '123456789012345678901234567890.5' '0.000000000000000000000000000001' '1.00000000000000011102230246251565404236316680908203125'
	     '1.00000000000000011102230246251565404236316680908203124' '1.00000000000000011102230246251565404236316680908203126'
	     '1e-2' '100e-2' '1e-400' '1.5s2' '1.5s' '1.5sin' '1s' '1s2' '-1.5s2' '0.10s2' '16r1F' '2r101' '-16rFF' '36rZZ' '1r5' '0r5' '2r1.1' '2r1e3' '1/2'
	     '1_000' '1_000_000.5' '1._5' '1.5_' '1.5_0' '1e_5' '1e-_5' '1.5e5_' '1.5e5_0' '_1' '-_1' '1__0' '1_' '-' '' 'abc' '.5' '+5' ' 5' 'NaN' 'Infinity' '-Infinity' 'nan'
	     '1.5e2x' '3.14159265358979323846264338327950288' '0.30000000000000004' '0.3' '5e-1' '1.0e-5' '12345.6789e-3' '0.0000000000000000000000000000001e31' )
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> insert: aString into: anotherString at: index [

	^ (anotherString copyFrom: 1 to: index - 1) , aString , (anotherString copyFrom: index to: anotherString size)
]

{ #category : 'data' }
VMPrimitiveOverridesTest >> numbersToRead [
	"Strings to read: the grammar's cases, the printStrings of the Floats printed and of Integers, and decimals near the ties of two Floats: the exact middle, cut at 17 to 40 digits, a digit more, or written with an exponent"

	| strings |
	strings := OrderedCollection withAll: self grammarInputs.
	self floatsToPrint do: [ :each | strings add: (self pharo: [ each printString ]) ].
	1 to: 150 do: [ :k |
		| n |
		n := (random next * (2 raisedTo: (random next * 70) floor)) floor.
		strings add: n printString; add: n negated printString ].
	strings add: SmallInteger maxVal printString; add: SmallInteger minVal printString; add: (SmallInteger maxVal + 1) printString.
	150 timesRepeat: [
		| f middle exact first cut |
		f := (Float fromIEEE64Bit: self randomBits64) abs.
		(f isFinite and: [ f > 0.0 and: [ f < Float fmax ] ]) ifTrue: [
			middle := (f asTrueFraction + f successor asTrueFraction) / 2.
			exact := self exactDecimalOf: middle.
			strings add: exact.
			first := exact findFirst: [ :c | c between: $1 and: $9 ].
			cut := (first + 16 + (random next * 24) floor) min: exact size.
			strings add: (exact copyFrom: 1 to: cut); add: exact , '1'; add: (exact copyFrom: 1 to: cut) , '1'.
			(exact includes: $.) ifTrue: [
				strings add: (exact copyWithout: $.) , 'e-' , (exact size - (exact indexOf: $.)) printString ] ] ].
	^ strings
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> outcomesOfReading: aString [
	"What Pharo's readers of numbers answer for aString, comparable as values (comparable:): for each reader, its answers, among them where it left its stream and what it left in it, or the class of its error"

	^ {
		  [ :s | | rs | rs := s readStream. { Number readFrom: rs. rs position. rs upToEnd } ].
		  [ :s | { s asNumber } ].
		  [ :s | { Number readFrom: s ifFail: [ #failed ] } ].
		  [ :s | | rs | rs := s readStream. { Number readFrom: rs ifFail: [ #failed ]. rs position } ].
		  [ :s | | rs | rs := s readStream. { Integer readFrom: rs. rs position. rs upToEnd } ].
		  [ :s | | rs | rs := s readStream. { Integer readFrom: rs ifFail: [ #failed ]. rs position } ].
		  [ :s | { Integer readFrom: s. Integer readFrom: s ifFail: [ #failed ]. Integer readFrom: s base: 10 } ].
		  [ :s | | rs | rs := s readStream. { Integer readFrom: rs base: 16. rs position } ].
		  [ :s | | rs | rs := s readStream. { (NumberParser on: rs) nextNumber. rs position } ].
		  [ :s | | rs | rs := s readStream. { (NumberParser on: rs) nextIntegerBase: 10. rs position } ].
		  [ :s | | rs | rs := s readStream. { (NumberParser on: rs) nextIntegerBase: 10 ifFail: [ #failed ]. rs position } ].
		  [ :s | | rs | rs := s readStream. { NumberParser parse: rs onError: [ :message :position | { message. position } ]. rs position } ].
		  [ :s | | rs | rs := s readStream. { Float readFrom: rs. rs position } ].
		  [ :s | | rs | rs := ('xy' , s , 'z') readStream. rs skip: 2. { Number readFrom: rs. rs position } ].
		  [ :s | | rs | rs := ReadStream on: s from: 1 to: (s size - 1 max: 0). { Number readFrom: rs. rs position. rs atEnd } ].
		  [ :s | { NumberParser isNumber: s } ] } collect: [ :reader |
		  self comparable: (self answerOf: [ reader value: aString ]) ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> pharo: aBlock [
	"The value of aBlock with Pharo's code"

	| hidden |
	hidden := VMPrimitiveOverrides hidden.
	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: hidden ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> randomBits64 [
	"A random 64-bit pattern"

	^ ((random next * (2 raisedTo: 32)) floor bitShift: 32) + (random next * (2 raisedTo: 32)) floor
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> randomBytes: n [

	^ (ByteArray new: n) collect: [ :each | (random next * 256) floor ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> readOnly: anObject [

	anObject beReadOnlyObject.
	^ anObject
]

{ #category : 'helpers' }
VMPrimitiveOverridesTest >> sameElements: anObject as: anotherObject [
	"anObject = anotherObject, and the same class; for collections, the same elements, identical (a stable sort keeps 1 before 1.0)"

	anObject class == anotherObject class ifFalse: [ ^ false ].
	(anObject isCollection and: [ anObject isString not and: [ anObject class ~~ ByteArray ] ])
		ifFalse: [ ^ anObject = anotherObject ].
	anObject size = anotherObject size ifFalse: [ ^ false ].
	anObject asArray with: anotherObject asArray do: [ :a :b | a == b ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'running' }
VMPrimitiveOverridesTest >> setUp [

	super setUp.
	random := Random seed: 42
]

{ #category : 'data' }
VMPrimitiveOverridesTest >> sortInputs [
	"Arrays of numbers and of strings, with repeated and equal but not identical elements; and arrays the plugin does not take"

	| inputs ints |
	inputs := OrderedCollection new.
	#( 0 1 2 3 7 32 100 1000 ) do: [ :n |
		ints := (1 to: n) collect: [ :each | (random next * 50) floor - 25 ].
		inputs
			add: ints;
			add: (ints collect: [ :each | each / 4.0 ]);
			add: (ints collect: [ :each | each even ifTrue: [ each ] ifFalse: [ each asFloat ] ]);
			add: (ints collect: [ :each | each * (2 raisedTo: 62) + each ]);
			add: (ints collect: [ :each | each odd ifTrue: [ (2 raisedTo: 70) ] ifFalse: [ (2 raisedTo: 70) asFloat ] ]);
			add: (ints collect: [ :each | each printString ]);
			add: (ints collect: [ :each | each even ifTrue: [ each printString asSymbol ] ifFalse: [ each printString ] ]);
			add: (ints collect: [ :each | (String with: (Character value: 300 + each)) , 'a' ]);
			add: (ints collect: [ :each | each = 0 ifTrue: [ Float nan ] ifFalse: [ each ] ]);
			add: (ints collect: [ :each | each = 0 ifTrue: [ 1/2 ] ifFalse: [ each ] ]);
			add: (ints collect: [ :each | each = 0 ifTrue: [ $a ] ifFalse: [ each ] ]) ].
	inputs add: { 1. 1.0. 1. 1.0 }; add: { 'b'. #b. 'a'. #a. 'b' }; add: { 3. 'a' }; add: { nil. 1 }.
	^ inputs
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testBase64Decode [

	VMPrimitiveOverrides hasSimdUTF ifFalse: [ ^ self skip: 'the VM has no SimdUTFPlugin' ].
	self base64Inputs do: [ :input |
		self encoders do: [ :encoder |
			self
				assert: [ encoder value decode: input ]
				isPharos: input printString , ' decoded by ' , encoder printString ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testBase64Encode [

	VMPrimitiveOverrides hasSimdUTF ifFalse: [ ^ self skip: 'the VM has no SimdUTFPlugin' ].
	(0 to: 100) , #( 1000 4096 ) do: [ :length |
		| bytes |
		bytes := self randomBytes: length.
		self encoders do: [ :encoder |
			self
				assert: [ encoder value encode: bytes ]
				isPharos: length printString , ' bytes encoded by ' , encoder printString ] ].
	self assert: [ ZnBase64Encoder new encode: #( 1 2 3 ) ] isPharos: 'an Array'
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testBase64UsesThePlugin [

	VMPrimitiveOverrides hasSimdUTF ifFalse: [ ^ self skip: 'the VM has no SimdUTFPlugin' ].
	self assert: (ZnBase64Encoder new simdUTFBase64DecodeOptionsFor: 'QUJD
QQ==') equals: 0.
	self assert: (ZnBase64Encoder new beForURLEncoding; simdUTFBase64DecodeOptionsFor: 'QUJDQQ') equals: 1.
	self assert: (ZnBase64Encoder new simdUTFBase64DecodeOptionsFor: 'QU
JD') isNil.
	self assert: ZnBase64Encoder new simdUTFBase64EncodeOptions equals: #( 0 0 0 ).
	self assert: (ZnBase64Encoder new breakLines; simdUTFBase64EncodeOptions) equals: #( 0 76 2 ).
	self assert: (ZnBase64Encoder new padding: $*; simdUTFBase64EncodeOptions) isNil.
	self assert: (ZnBase64Encoder new lineEndConvention: #lf; breakLinesAt: 8; simdUTFBase64EncodeOptions) equals: #( 0 8 0 ).
	"every configuration of the comparisons is a valid one, so that they compare answers, not errors"
	self encoders do: [ :each | self assert: (each value isKindOf: ZnBase64Encoder) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testFloatPrinting [

	VMPrimitiveOverrides hasFloatPrinting ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.3 or later' ].
	self floatsToPrint do: [ :f |
		| label |
		label := (self pharo: [ f printString ]) , ' (' , f asIEEE64BitWord printString , ')'.
		self assert: [ f printString ] isPharos: label.
		self assert: [ String streamContents: [ :stream | f printOn: stream ] ] isPharos: label.
		self assert: [ String streamContents: [ :stream | (f printOn: stream base: 10) == f ] ] isPharos: label.
		self assert: [ f displayString ] isPharos: label.
		self assert: [ f storeString ] isPharos: label.
		self assert: [ f printString: 10 ] isPharos: label.
		self assert: [ f printStringBase: 16 ] isPharos: label.
		self assert: [ f printPaddedWith: $  to: 30 ] isPharos: label.
		self assert: [ { f. f } printString ] isPharos: label.
		self assert: [ FloatPrintPolicy value: InexactFloatPrintPolicy new during: [ f printString ] ] isPharos: label.
		(f isFinite and: [ f ~= 0.0 ]) ifTrue: [
			self assert: [ String streamContents: [ :stream | (f abs absPrintExactlyOn: stream base: 10) == f abs ] ] isPharos: label.
			self assert: [ String streamContents: [ :stream | f abs absPrintExactlyOn: stream base: 2 ] ] isPharos: label ] ].
	self assert: 24.3305206298828125 printString equals: '24.330520629882813'.
	self assert: Float negativeZero printString equals: '-0.0'.
	self assert: 1.0e-4 printString equals: '0.0001'.
	self assert: 1.0e6 printString equals: '1.0e6'.
	self assert: 1.5 printString class equals: ByteString
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testFloatPrintingUsesThePlugin [

	VMPrimitiveOverrides hasFloatPrinting ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.3 or later' ].
	self assert: (1.5 primPrintMode: 1) equals: '1.5'.
	self assert: (-1.5 primPrintMode: 1) equals: '-1.5'.
	self assert: (Float negativeZero primPrintMode: 1) equals: '-0.0'.
	self assert: (1.0e100 primPrintMode: 0) equals: '1.0e100'.
	self assert: (0.0 primPrintMode: 0) isNil.
	self assert: (-1.5 primPrintMode: 0) isNil.
	self assert: (Float infinity primPrintMode: 1) isNil.
	self assert: (Float nan primPrintMode: 1) isNil.
	self assert: (1.5 primPrintMode: 2) isNil.
	self assert: (1.5 primPrintMode: nil) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testIsPureTranslation [

	self assert: MatrixTransform2x3 identity isPureTranslation.
	self assert: (MatrixTransform2x3 withOffset: 3 @ 4) isPureTranslation.
	self deny: (MatrixTransform2x3 withScale: 2) isPureTranslation.
	self deny: (MatrixTransform2x3 withAngle: 30) isPureTranslation.
	self deny: ((MatrixTransform2x3 identity) a12: 0.5; yourself) isPureTranslation.
	self deny: ((MatrixTransform2x3 identity) a21: 0.5; yourself) isPureTranslation
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testMD5 [

	| md5 |
	self assert: (MD5 hashMessage: '') hex equals: 'd41d8cd98f00b204e9800998ecf8427e'.
	self assert: (MD5 hashMessage: 'abc') hex equals: '900150983cd24fb0d6963f7d28e17f72'.
	self assert: (MD5 hashMessage: (String new: 1000 withAll: $a)) hex equals: 'cabe45dcc9ae5b66ba86600cca6b8ba8'.
	md5 := MD5 basicNew initialize; yourself.
	self deny: md5 finalValue isReadOnlyObject.
	self deny: md5 finalValue == (MD5 basicNew initialize; yourself) finalValue
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testNumberReading [

	VMPrimitiveOverrides hasNumberParsing ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.3 or later' ].
	self numbersToRead do: [ :string |
		| fast pharo |
		fast := self outcomesOfReading: string.
		pharo := self pharo: [ self outcomesOfReading: string ].
		fast with: pharo do: [ :a :b |
			self assert: a = b description: [ string printString , ' read as ' , a printString , ', by Pharo''s code as ' , b printString ] ] ].
	"the setting maxExponent"
	#( '1.5e3' '1.5e4' '1e3' '1e4' '0e9' '-2.5d-3' '2.5q-4' ) do: [ :string |
		| maximum |
		maximum := NumberParser maxExponent.
		[ NumberParser maxExponent: 3.
		self
			assert: (self outcomesOfReading: string)
			equals: (self pharo: [ self outcomesOfReading: string ]) ] ensure: [ NumberParser maxExponent: maximum ] ].
	"the literals of the compiler"
	#( '#(1.5e3 2r101 -7 1.0e-5 3s2 16rFF 1e2 0.1 -0.0 123456789012345678901234567890 1.0e-310 2.5e-3)' '1_000' '3 + 4.5e1' '1e' '2r' ) do: [ :source |
		self
			assert: (self comparable: (self answerOf: [ Smalltalk compiler evaluate: source ]))
			equals: (self pharo: [ self comparable: (self answerOf: [ Smalltalk compiler evaluate: source ]) ]) ].
	self assert: (Smalltalk compiler evaluate: '-0.0') asIEEE64BitWord equals: Float negativeZero asIEEE64BitWord
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testNumberReadingUsesThePlugin [

	| stream |
	VMPrimitiveOverrides hasNumberParsing ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.3 or later' ].
	stream := 'x1.5e2y' readStream.
	stream next.
	self assert: (stream primNextNumberMode: 0 maxExponent: 10000) equals: 150.0.
	self assert: stream position equals: 6.
	stream := '-42.' readStream.
	self assert: (stream primNextNumberMode: 0 maxExponent: 10000) equals: -42.
	self assert: stream position equals: 3.
	stream := '12.5' readStream.
	self assert: (stream primNextNumberMode: 1 maxExponent: 0) equals: 12.
	self assert: stream position equals: 2.
	#( '1.5s2' '16rFF' '1_0' '1e-2' '4.9e-324' '1.0e400' 'abc' '' '1152921504606846976' ) do: [ :each |
		stream := each readStream.
		self assert: (stream primNextNumberMode: 0 maxExponent: 10000) isNil.
		self assert: stream position equals: 0 ].
	stream := '1.0e6' readStream.
	self assert: (stream primNextNumberMode: 0 maxExponent: 5) isNil.
	self assert: ('1' readStream primNextNumberMode: 2 maxExponent: 0) isNil.
	self assert: ('1' readStream primNextNumberMode: 0 maxExponent: nil) isNil.
	self assert: ((ReadStream on: '1.5' asWideString) primNextNumberMode: 0 maxExponent: 0) isNil.
	self assert: ((ReadStream on: #( 1 2 )) primNextNumberMode: 0 maxExponent: 0) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testOverridesArePresent [

	#( #( SequenceableCollection sort ) #( SequenceableCollection sorted ) #( OrderedCollection sort ) #( SortedCollection reSort )
	   #( ZnBase64Encoder encode: ) #( ZnBase64Encoder decode: ) #( MD5 initialize ) #( SmallInteger printStringBase:nDigits: ) #( SmallInteger printStringBase: )
	   #( SmallInteger printOn:base:length:padded: ) #( Float printOn:base: ) #( Float absPrintExactlyOn:base: ) #( Number printStringBase: )
	   #( NumberParser nextNumber ) #( NumberParser nextIntegerBase: ) #( NumberParser nextIntegerBase:ifFail: )
	   #( 'Number class' readFrom: ) #( 'Number class' readFrom:ifFail: ) #( 'Integer class' readFrom:base: ) #( 'Integer class' readFrom:ifFail: )
	   #( MatrixTransform2x3 isPureTranslation ) #( FastInflateStream decompressBlock:with: ) #( 'CRC class' update:from:to:in: )
	   #( 'Adler32 class' update:from:to:in: ) #( ZipWriteStream deflateBlock:chainLength:goodMatch: )
	   #( DeflateStream updateHashTable:delta: ) #( ZipEncoder privateSendBlock:with:with:with: )
	   #( SHA256 hashStream: ) #( SHA256 processBuffer: ) #( Integer gcd: )
	   #( PackageOrganizer packageMatchingExtensionName: ) #( PackageOrganizer basicRegisterPackage: ) #( PackageOrganizer basicUnregisterPackage: ) ) do: [ :each |
		| class |
		class := Smalltalk globals at: each first asString substrings first asSymbol.
		(each first asString endsWith: ' class') ifTrue: [ class := class class ].
		self
			assert: (class >> each second) package name
			equals: 'VM-Plugins-Primitives-Overrides' ].
	"the methods that the overrides send instead of Pharo's code are Pharo's"
	self assert: (Array lookupSelector: #sorted:) methodClass equals: SequenceableCollection.
	self assert: (Array lookupSelector: #sort:) methodClass equals: SequenceableCollection
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testPlugins [

	self assert: (VMPrimitiveOverrides hasTimSort isKindOf: Boolean).
	self assert: (VMPrimitiveOverrides hasSimdUTF isKindOf: Boolean).
	self assert: (VMPrimitiveOverrides hasPrinting isKindOf: Boolean).
	self assert: (VMPrimitiveOverrides hasFloatPrinting isKindOf: Boolean).
	self assert: (VMPrimitiveOverrides hasNumberParsing isKindOf: Boolean).
	self assert: (VMPrimitiveOverrides hasGcd isKindOf: Boolean).
	self assert: (VMPrimitiveOverrides hasSHA256 isKindOf: Boolean).
	self assert: (VMPrimitiveOverrides hasLookup isKindOf: Boolean).
	self deny: (self pharo: [ VMPrimitiveOverrides usesTimSort or: [ VMPrimitiveOverrides usesSimdUTF or: [ VMPrimitiveOverrides usesSHA256 ] ] ])
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testPluginsCachedByAnOlderPackage [
	"An image in which an older version of this package filled the cache in this session, and a newer one was loaded since (Monticello does not run the class-side initialize again): the cache lacks the newer keys, and HasSHA256 is nil. The checks then ask the VM again, and SHA256 still hashes"

	| pool fresh |
	pool := VMPrimitiveOverrides classPool.
	VMPrimitiveOverrides hasSHA256.
	fresh := VMPrimitiveOverrides plugins copy.
	[
	#( #( #sha256 #hasSHA256 ) #( #floatPrinting #hasFloatPrinting ) #( #numberParsing #hasNumberParsing ) #( #printing #hasPrinting )
	   #( #SimdUTFPlugin #hasSimdUTF ) #( #TimSortPlugin #hasTimSort ) #( #gcd #hasGcd ) #( #lookup #hasLookup ) ) do: [ :each |
		pool at: #Plugins put: (fresh copy removeKey: each first; yourself).
		pool at: #HasSHA256 put: nil.
		pool at: #PluginsSession put: Smalltalk session.
		self assert: (VMPrimitiveOverrides perform: each second) equals: (fresh at: each first).
		self assert: (VMPrimitiveOverrides plugins at: each first) equals: (fresh at: each first).
		pool at: #Plugins put: (fresh copy removeKey: each first; yourself).
		pool at: #HasSHA256 put: nil.
		pool at: #PluginsSession put: Smalltalk session.
		self assert: (SHA256 hashMessage: 'abc') hex equals: 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'.
		self assert: (SHA256 new hmac key: 'key' asByteArray; digestMessage: 'The quick brown fox jumps over the lazy dog' asByteArray) hex
			equals: 'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8' ] ]
		ensure: [ pool at: #PluginsSession put: nil ].
	self assert: VMPrimitiveOverrides plugins equals: fresh.
	self assert: VMPrimitiveOverrides hasSHA256 equals: (fresh at: #sha256)
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testPrimitiveErrorCodes [
	"The codes of the failures of primitive_printfloat and primitive_parsenumber (pharo-vm, docs/UtilsPlugin.md, Primitive contract), through methods compiled for any receiver"

	| print print0 read stream codeOf |
	VMPrimitiveOverrides hasFloatPrinting ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.3 or later' ].
	print := Object compiler compile: 'code: mode <primitive: ''primitive_printfloat'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	print0 := Object compiler compile: 'code <primitive: ''primitive_printfloat'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	read := Object compiler compile: 'code: mode max: e <primitive: ''primitive_parsenumber'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	codeOf := [ :method :receiver :arguments | method valueWithReceiver: receiver arguments: arguments ].
	self assert: (codeOf value: print value: 1.5 value: #( 1 )) equals: '1.5'.
	self assert: (codeOf value: print0 value: 1.5 value: #(  )) equals: #( #failed #'bad number of arguments' ).
	{ 3. nil. 1 / 2. '1.5' } do: [ :each |
		self assert: (codeOf value: print value: each value: #( 1 )) equals: #( #failed #'bad receiver' ) ].
	{ 2. -1. nil. 1.0 } do: [ :each |
		self assert: (codeOf value: print value: 1.5 value: { each }) equals: #( #failed #'bad argument' ) ].
	{ Float nan. Float infinity. Float negativeInfinity } do: [ :each |
		self assert: (codeOf value: print value: each value: #( 1 )) equals: #( #failed #'bad argument' ) ].
	{ 0.0. Float negativeZero. -1.5 } do: [ :each |
		self assert: (codeOf value: print value: each value: #( 0 )) equals: #( #failed #'bad argument' ) ].
	stream := '12.5x' readStream.
	self assert: (codeOf value: read value: stream value: #( 0 10000 )) equals: 12.5.
	self assert: stream position equals: 4.
	self assert: (codeOf value: read value: stream value: #( 0 10000 )) equals: #( #failed #'inappropriate operation' ).
	self assert: stream position equals: 4.
	{ 3. nil. ReadStream on: #( 1 2 ). ReadStream on: '12' asWideString. ReadStream on: #'12'. self readOnly: '12' readStream.
	  '12' readStream instVarAt: 2 put: 3; yourself. '12' readStream instVarAt: 3 put: 5; yourself. '12' readStream instVarAt: 2 put: -1; yourself.
	  '12' readStream instVarAt: 2 put: nil; yourself } do: [ :each |
		self assert: (codeOf value: read value: each value: #( 0 10000 )) equals: #( #failed #'bad receiver' ) ].
	{ #( 2 10000 ). #( nil 10000 ). #( 0 nil ). #( 1 1.5 ) } do: [ :each |
		stream := '12' readStream.
		self assert: (codeOf value: read value: stream value: each) equals: #( #failed #'bad argument' ).
		self assert: stream position equals: 0 ]
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testPrintStringBaseNDigits [

	self assert: (0 printStringBase: 10 nDigits: 3) equals: '000'.
	self assert: (255 printStringBase: 16 nDigits: 4) equals: '00FF'.
	self assert: (35 printStringBase: 36 nDigits: 1) equals: 'Z'.
	self assert: (SmallInteger maxVal printStringBase: 10 nDigits: 19) equals: SmallInteger maxVal printString.
	(0 to: 2000 by: 7) do: [ :each |
		2 to: 36 do: [ :base |
			self
				assert: (each printStringBase: base nDigits: 12)
				equals: (each printStringBase: base length: 12 padded: true) ] ].
	self assert: (1234 printStringBase: 10 nDigits: 4) class equals: ByteString
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testPrinting [

	| values |
	VMPrimitiveOverrides hasPrinting ifFalse: [ ^ self skip: 'the VM has no UtilsPlugin of version 1.2 or later' ].
	values := OrderedCollection new.
	values addAll: { 0. 1. -1. 9. 10. -10. 35. 36. 255. -256. SmallInteger maxVal. SmallInteger minVal. SmallInteger maxVal - 1. SmallInteger minVal + 1 }.
	1 to: 300 do: [ :k | values add: ((random next * (2 raisedTo: (random next * 61) floor)) floor * (random next < 0.5 ifTrue: [ -1 ] ifFalse: [ 1 ])) ].
	values do: [ :value |
		self assert: [ value printString ] isPharos: value printString.
		self assert: [ value displayString ] isPharos: value printString.
		self assert: [ String streamContents: [ :stream | value printOn: stream ] ] isPharos: value printString.
		self assert: [ value printPaddedWith: $  to: 12 ] isPharos: value printString.
		#( 2 3 8 10 16 36 ) do: [ :base |
			self assert: [ value printStringBase: base ] isPharos: value printString.
			self assert: [ value printStringRadix: base ] isPharos: value printString.
			#( 0 1 5 25 70 ) do: [ :length |
				self assert: [ value printStringBase: base length: length padded: true ] isPharos: value printString.
				self assert: [ value printStringBase: base length: length padded: false ] isPharos: value printString.
				value >= 0 ifTrue: [
					self assert: [ value printStringBase: base nDigits: length ] isPharos: value printString ] ] ] ].
	"the arguments that the primitive refuses run Pharo's code: its answers, or its errors"
	self assert: [ 5 printStringBase: 37 ] isPharos: 'base 37'.
	self assert: [ 5 printStringBase: 1 ] isPharos: 'base 1'.
	self assert: [ 12345 printStringBase: 10 nDigits: 3 ] isPharos: 'too many digits'.
	self assert: [ -5 printStringBase: 10 nDigits: 3 ] isPharos: 'negative'.
	self assert: [ String streamContents: [ :stream | 5 printOn: stream base: 10 length: 3 padded: nil ] ] isPharos: 'padded: nil'.
	self assert: [ String streamContents: [ :stream | 5 printOn: stream base: 10 length: nil padded: true ] ] isPharos: 'length nil'.
	self assert: [ (2 raisedTo: 200) printString ] isPharos: 'a LargePositiveInteger'.
	self assert: [ (2 raisedTo: 200) negated printStringBase: 16 ] isPharos: 'a LargeNegativeInteger'.
	self assert: [ (1 to: 20) asArray printString ] isPharos: 'an Array'.
	self assert: 1234 printString class equals: ByteString.
	self assert: (Array with: 3 with: 4) printString equals: '#(3 4)'
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testZip [
	"gzip and zlib round trips, CRC-32 and Adler-32 of known values, through the ZipPlugin when the VM has it, else through Pharo's code"

	| bytes |
	self assert: (CRC update: 16rFFFFFFFF from: 1 to: 9 in: '123456789' asByteArray) equals: (16rCBF43926 bitXor: 16rFFFFFFFF).
	self assert: (Adler32 update: 1 from: 1 to: 9 in: 'Wikipedia' asByteArray) equals: 16r11E60398.
	self assert: (CRC update: 7 from: 1 to: 0 in: #[]) equals: 7.
	#( 0 1 100 70000 ) do: [ :n |
		bytes := (ByteArray new: n) collect: [ :each | (random next * 4) floor + 65 ].
		self assert: (GZipReadStream on: ((GZipWriteStream on: (ByteArray new: 100) writeStream) in: [ :out |
			out nextPutAll: bytes; close. out encodedStream contents ])) upToEnd asByteArray equals: bytes.
		self assert: (ZLibReadStream on: ((ZLibWriteStream on: (ByteArray new: 100) writeStream) in: [ :out |
			out nextPutAll: bytes; close. out encodedStream contents ])) upToEnd asByteArray equals: bytes ].
	self
		should: [ (GZipReadStream on: #[ 31 139 8 0 0 0 0 0 0 3 255 255 255 255 255 255 ]) upToEnd ]
		raise: Error
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testSort [

	VMPrimitiveOverrides hasTimSort ifFalse: [ ^ self skip: 'the VM has no TimSortPlugin' ].
	self sortInputs do: [ :input |
		self assert: [ input copy sort ] isPharos: 'sort of ' , input printString.
		self assert: [ input sorted ] isPharos: 'sorted of ' , input printString.
		self assert: [ input asOrderedCollection sort ] isPharos: 'OrderedCollection sort of ' , input printString.
		self assert: [ input asOrderedCollection removeFirst: (input size min: 2); addFirst: 5; sort; yourself ] isPharos: 'OrderedCollection sort of ' , input printString.
		self assert: [ input asOrderedCollection sorted ] isPharos: 'OrderedCollection sorted of ' , input printString.
		self assert: [ input asSortedCollection asArray = (input sorted: [ :a :b | a <= b ]) ] isPharos: 'asSortedCollection of ' , input printString.
		self assert: [ (input asSortedCollection: [ :a :b | a >= b ]) asArray ] isPharos: 'asSortedCollection: of ' , input printString.
		self assert: [ (input asSortedCollection sort; yourself) asArray = (input sorted: [ :a :b | a <= b ]) ] isPharos: 'SortedCollection sort of ' , input printString ]
]

{ #category : 'tests' }
VMPrimitiveOverridesTest >> testSortOfOtherCollections [

	self assert: (5 to: 1 by: -1) sorted equals: #( 1 2 3 4 5 ).
	self assert: 'hello' sorted equals: 'ehllo'.
	self assert: #( 3 1 2 ) asSortedCollection class equals: SortedCollection.
	self assert: (#( 3 1 2 ) asSortedCollection add: 0; yourself) asArray equals: #( 0 1 2 3 ).
	self assert: ((#( 3 1 2 ) asSortedCollection: [ :a :b | a > b ]) sort; sortBlock) notNil.
	self should: [ #( 3 1 2 ) sort ] raise: ModificationForbidden.
	self assert: (#( 3 1 2 ) asSet sorted) equals: #( 1 2 3 ).
	self assert: (Array new: 0) sort equals: #(  ).
	self assert: OrderedCollection new sort isEmpty
]
