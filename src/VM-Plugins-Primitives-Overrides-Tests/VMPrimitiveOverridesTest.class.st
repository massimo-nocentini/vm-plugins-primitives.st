"
I check the overrides of `VM-Plugins-Primitives-Overrides`: each answers what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`. The comparisons of sorting and base64 are skipped when the VM has no TimSortPlugin or SimdUTFPlugin (`testPlugins` says which it has); the others run on any VM.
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
VMPrimitiveOverridesTest >> insert: aString into: anotherString at: index [

	^ (anotherString copyFrom: 1 to: index - 1) , aString , (anotherString copyFrom: index to: anotherString size)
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
VMPrimitiveOverridesTest >> randomBytes: n [

	^ (ByteArray new: n) collect: [ :each | (random next * 256) floor ]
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
VMPrimitiveOverridesTest >> testOverridesArePresent [

	#( #( SequenceableCollection sort ) #( SequenceableCollection sorted ) #( OrderedCollection sort ) #( SortedCollection reSort )
	   #( ZnBase64Encoder encode: ) #( ZnBase64Encoder decode: ) #( MD5 initialize ) #( SmallInteger printStringBase:nDigits: ) #( SmallInteger printStringBase: )
	   #( SmallInteger printOn:base:length:padded: )
	   #( MatrixTransform2x3 isPureTranslation ) #( FastInflateStream decompressBlock:with: ) #( 'CRC class' update:from:to:in: )
	   #( 'Adler32 class' update:from:to:in: ) #( ZipWriteStream deflateBlock:chainLength:goodMatch: )
	   #( DeflateStream updateHashTable:delta: ) #( ZipEncoder privateSendBlock:with:with:with: ) ) do: [ :each |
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
	self deny: (self pharo: [ VMPrimitiveOverrides usesTimSort or: [ VMPrimitiveOverrides usesSimdUTF ] ])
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
