"
I check the override of `String class>>#stringHash:initialHash:` (package `VM-Plugins-Primitives-Overrides-Strings`) and Pharo's code that the package puts in `WideString class` and `WideSymbol class`. Every answer, or the class of every error, is compared with that of `reference:from:`, my own loop (the arithmetic of the primitive in Smalltalk: the low 28 bits of (hash + element) * 16r19660D), both with the override's fast path and with `VMPrimitiveOverrides hidden: true` (Pharo's code), and some with constants answered by Pharo's code in a fresh image (`testKnownAnswers`). The inputs: random ByteStrings of every length from 0 to 2,000 whose bytes take all 256 values, strings of only 0 and only 255 bytes, from initial hashes of every range (0, the bounds of 28 and 32 bits, negative ones, `SmallInteger maxVal` and `minVal`, random SmallIntegers of both signs, LargeIntegers, where the primitive is not called, and objects that are not integers, where every way raises the same error); every ByteSymbol and WideSymbol of the image and the ByteStrings and WideStrings it holds; WideStrings, ByteArrays, Arrays and other objects, which keep Pharo's code; `String>>#hash` of WideStrings and WideSymbols; and the methods of Pharo that send it to `String` (`MCMethodDefinition>>#hash`, `Path>>#hash`). I also check the switch (`VMPrimitiveStringOverrides minimum`): never the primitive when hidden or without it, else from 3 bytes on Cog and from 1 byte elsewhere; and that the override sends nothing but the methods of `VMPrimitiveStringOverrides`, so that an older version of `VM-Plugins-Primitives-Overrides-Support` cannot take a method it needs. Without the `MiscPrimitivePlugin`'s `primitiveStringHash` the comparisons still run (Pharo's code answers every way), and only the checks of the primitive's switch skip.
"
Class {
	#name : 'VMPrimitiveOverridesStringHashTest',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> answerOf: aBlock [
	"{ #value. the answer } or { #error. the class of the error }"

	^ [ { #value. aBlock value } ]
		  on: Error
		  do: [ :error | { #error. error class } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> assertHashOf: anObject from: speciesHash [
	"String stringHash: anObject initialHash: speciesHash answers, or raises, what reference:from: does, with the fast path and with Pharo's code"

	| expected |
	expected := self answerOf: [ self reference: anObject from: speciesHash ].
	self assert: (self answerOf: [ String stringHash: anObject initialHash: speciesHash ]) equals: expected.
	self assert: (self pharo: [ self answerOf: [ String stringHash: anObject initialHash: speciesHash ] ]) equals: expected
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> assertStrings: strings from: hashes [
	"The answers for every string of strings and every initial hash of hashes are those of reference:from:, with the fast path and with Pharo's code (hidden, set once for the whole collection)"

	| expected pharo |
	expected := strings collect: [ :each | hashes collect: [ :hash | self reference: each from: hash ] ].
	pharo := self pharo: [ strings collect: [ :each | hashes collect: [ :hash | String stringHash: each initialHash: hash ] ] ].
	strings with: expected do: [ :each :answers |
		hashes with: answers do: [ :hash :answer |
			(String stringHash: each initialHash: hash) = answer ifFalse: [
				self fail: 'the hash of a ' , each class name , ' of size ' , each size printString , ' from ' , hash printString ] ] ].
	pharo with: expected do: [ :answers :expectedAnswers |
		answers = expectedAnswers ifFalse: [ self fail: 'Pharo''s code (hidden) and reference:from: differ' ] ]
]

{ #category : 'data' }
VMPrimitiveOverridesStringHashTest >> initialHashes [
	"Initial hashes of every range of SmallIntegers: 0, the bounds of 14, 28, 32 and 60 bits, negative ones, and random ones of both signs"

	| hashes |
	hashes := OrderedCollection new.
	hashes addAll: #( 0 1 2 255 16383 16384 13312 16rFFFFFFF 16r10000000 16r1FFFFFFF 16r7FFFFFFF 16r80000000 16rFFFFFFFF 16r100000000 16r123456789AB -1 -2 -13312 -16384 -16rFFFFFFF -16r10000000 -16r80000000 -16r100000000 ).
	hashes
		add: SmallInteger maxVal;
		add: SmallInteger maxVal - 1;
		add: SmallInteger minVal;
		add: SmallInteger minVal + 1.
	10 timesRepeat: [
		hashes add: (random nextInteger: SmallInteger maxVal).
		hashes add: (random nextInteger: SmallInteger maxVal) negated.
		hashes add: (random nextInteger: 16r7FFFFFFF) - 16r40000000 ].
	^ hashes asArray
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> pharo: aBlock [

	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: false ]
]

{ #category : 'data' }
VMPrimitiveOverridesStringHashTest >> randomByteString: size [
	"A ByteString of size random bytes, of all 256 values"

	^ (ByteString new: size) collect: [ :each | Character value: (random nextInteger: 256) - 1 ]
]

{ #category : 'data' }
VMPrimitiveOverridesStringHashTest >> randomWideString: size [
	"A WideString of size random code points, below 256 or up to 16r10FFFF"

	| string |
	string := WideString new: size.
	1 to: size do: [ :index |
		string at: index put: (Character value: (random next < 0.5
					  ifTrue: [ (random nextInteger: 256) - 1 ]
					  ifFalse: [ (random nextInteger: 16r110000) - 1 ])) ].
	^ string
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> reference: aString from: speciesHash [
	"The hash that Pharo's String class>>#stringHash:initialHash: answers, computed another way: the arithmetic of the primitive, the low 28 bits of (hash + element) * 16r19660D for each element, from the low 28 bits of speciesHash. It reads aString as Pharo's code does (size, basicAt:), so that it raises the same errors"

	| hash |
	hash := speciesHash bitAnd: 16rFFFFFFF.
	1 to: aString size do: [ :index | hash := hash + (aString basicAt: index) * 16r19660D bitAnd: 16rFFFFFFF ].
	^ hash
]

{ #category : 'running' }
VMPrimitiveOverridesStringHashTest >> setUp [

	super setUp.
	random := Random seed: 28657
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testAllLengths [
	"Random ByteStrings and ByteSymbols of every length from 0 to 2,000, each from 6 initial hashes taken in turn from initialHashes, and those of the lengths 0 to 64 from all of them (the sizes around the switch among them)"

	| hashes strings |
	hashes := self initialHashes.
	strings := (0 to: 2000) collect: [ :size | self randomByteString: size ].
	self assertStrings: (strings first: 65) from: hashes.
	self assertStrings: ((strings first: 65) collect: [ :each | each asSymbol ]) from: hashes.
	strings doWithIndex: [ :each :index |
		self assertStrings: { each } from: ((0 to: 5) collect: [ :k | hashes at: index * 7 + k \\ hashes size + 1 ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testExtremeBytes [
	"Strings of only 0 bytes and only 255 bytes, of sizes around the powers of two, and every single byte"

	| strings |
	strings := OrderedCollection new.
	#( 0 1 2 3 7 8 9 15 16 17 255 256 257 1023 1024 1025 4096 65537 ) do: [ :size |
		strings add: (ByteString new: size withAll: (Character value: 0)).
		strings add: (ByteString new: size withAll: (Character value: 255)) ].
	0 to: 255 do: [ :byte | strings add: (String with: (Character value: byte)) ].
	self assertStrings: strings from: self initialHashes
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testHashesUnchanged [
	"String>>#hash of ByteStrings and ByteSymbols sends ByteString class>>#stringHash:initialHash:, which is Pharo's; that of WideStrings and WideSymbols the copy of Pharo's code in their class: they answer reference:from: from 13312, with the fast path and hidden, and every Symbol of the image is where its hash puts it in the table of Symbols"

	| strings |
	strings := OrderedCollection new.
	strings addAll: #( '' 'a' 'ab' 'abc' 'stringHash:initialHash:' #yourself #+ #ab ).
	#( 0 1 2 3 5 20 100 ) do: [ :size |
		strings add: (self randomWideString: size).
		strings add: (self randomWideString: size) asSymbol ].
	strings do: [ :each |
		self assert: each hash equals: (self reference: each from: 13312).
		self assert: (self pharo: [ each hash ]) equals: (self reference: each from: 13312) ].
	Symbol allSymbols do: [ :each | self assert: each asString asSymbol == each ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testImageStrings [
	"Every ByteSymbol and WideSymbol of the image, and the ByteStrings and WideStrings it holds, from the initial hashes of Pharo's callers (0, 13312) and two others"

	| strings |
	strings := OrderedCollection new.
	strings addAll: Symbol allSymbols.
	strings addAll: (ByteString allInstances first: (ByteString allInstances size min: 20000)).
	strings addAll: WideString allInstances.
	self assertStrings: strings asArray from: #( 0 13312 -1 16r123456789AB )
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testKnownAnswers [
	"Answers of Pharo's code in a fresh Pharo 15 image (String stringHash:initialHash: and ByteString stringHash:initialHash:), for the override, Pharo's code (hidden), reference:from:, ByteString's primitive and the copies in WideString class and WideSymbol class"

	{ { ''. 0. 0 }. { 'a'. 0. 161458925 }. { 'abc'. 0. 135459374 }. { 'abc'. 13312. 238630446 }. { #yourself. 13312. 204550593 }.
	  { 'stringHash:initialHash:'. -1. 146909672 }. { ByteString new: 1001 withAll: $a. 0. 125111461 }.
	  { ByteString new: 300 withAll: (Character value: 255). SmallInteger maxVal. 906011 }.
	  { String withAll: ((0 to: 255) collect: [ :byte | Character value: byte ]). SmallInteger minVal. 42146176 }.
	  { 'Pharo'. 16r123456789AB. 187240561 }. { WideString with: (Character value: 300) with: $a. 13312. 41850105 }.
	  { WideString new: 40 withAll: (Character value: 16r10FFFF). 0. 83434152 } } do: [ :each |
		| string hash |
		string := each first.
		hash := each second.
		self assert: (String stringHash: string initialHash: hash) equals: each third.
		self assert: (self pharo: [ String stringHash: string initialHash: hash ]) equals: each third.
		self assert: (self reference: string from: hash) equals: each third.
		self assert: (string class stringHash: string initialHash: hash) equals: each third.
		self assert: (string asSymbol class stringHash: string initialHash: hash) equals: each third ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testNotSmallIntegerInitialHashes [
	"LargeIntegers, where the override does not call the primitive, and objects that are not integers, where every way raises the same error"

	| strings |
	strings := { ''. 'a'. 'abc'. self randomByteString: 300. #yourself. self randomWideString: 30 }.
	{ SmallInteger maxVal + 1. SmallInteger minVal - 1. 1 bitShift: 64. (1 bitShift: 64) negated. (1 bitShift: 100) + 5. (1 bitShift: 100) negated - 5. nil. 1.5. 1/2. '3'. $a } do: [ :hash |
		strings do: [ :each | self assertHashOf: each from: hash ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testOtherClasses [
	"WideStrings, WideSymbols, ByteArrays, Arrays and Intervals of integers, and objects that are not collections keep Pharo's code: the same answers or the same errors, from String, WideString class and WideSymbol class"

	| objects |
	objects := OrderedCollection new.
	#( 0 1 2 3 30 300 ) do: [ :size |
		objects add: (self randomWideString: size).
		objects add: ((self randomByteString: size) asByteArray).
		objects add: ((1 to: size) collect: [ :each | (random nextInteger: 16r40000000) - 1 ]) ].
	objects add: (self randomWideString: 20) asSymbol.
	objects add: (1 to: 10).
	objects add: (Text fromString: 'abc').
	objects add: Object new.
	objects add: nil.
	objects add: 3.
	#( 0 13312 -1 ) do: [ :hash |
		objects do: [ :each |
			self assertHashOf: each from: hash.
			self assert: (self answerOf: [ WideString stringHash: each initialHash: hash ]) equals: (self answerOf: [ self reference: each from: hash ]).
			self assert: (self answerOf: [ WideSymbol stringHash: each initialHash: hash ]) equals: (self answerOf: [ self reference: each from: hash ]) ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testPackages [
	"The override and the copies of Pharo's code are in VM-Plugins-Primitives-Overrides-Strings; the override reads the switch, the global variable VMPrimitiveStringHashMinimum, and sends to VMPrimitiveStringOverrides (VM-Plugins-Primitives-Overrides-Strings-Support) only methods of that package, and nothing to VMPrimitiveOverrides, so that loading an older version of the other packages takes nothing it needs"

	| override |
	override := String class >> #stringHash:initialHash:.
	{ override. WideString class >> #stringHash:initialHash:. WideSymbol class >> #stringHash:initialHash: } do: [ :each |
		self assert: each package name equals: 'VM-Plugins-Primitives-Overrides-Strings' ].
	self assert: (ByteString class >> #stringHash:initialHash:) package name equals: 'Collections-Strings'.
	self assert: (ByteSymbol class >> #stringHash:initialHash:) package name equals: 'Collections-Strings'.
	self assert: VMPrimitiveStringOverrides package name equals: 'VM-Plugins-Primitives-Overrides-Strings-Support'.
	self assert: (override literals includes: (Smalltalk globals associationAt: #VMPrimitiveStringHashMinimum)).
	self assert: (override literals includes: (Smalltalk globals associationAt: #VMPrimitiveStringOverrides)).
	self deny: (override literals includes: (Smalltalk globals associationAt: #VMPrimitiveOverrides)).
	self assert: (override messages select: [ :selector | VMPrimitiveStringOverrides class includesSelector: selector ]) asArray equals: #( #primStringHash:initialHash: ).
	self assert: ((VMPrimitiveStringOverrides class >> #primStringHash:initialHash:) package name) equals: 'VM-Plugins-Primitives-Overrides-Strings-Support'
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testPharoCallers [
	"MCMethodDefinition>>#hash and Path>>#hash, which send String stringHash:initialHash:, answer what reference:from: computes from their strings, with the fast path and hidden; Path>>#hash of segments of 0 to 3 bytes too"

	| definitions paths expected |
	definitions := ((Object methods first: 50) , (String class methods first: 10)) collect: [ :method |
		               MCMethodDefinition
			               className: method methodClass instanceSide name
			               classIsMeta: method methodClass isMeta
			               selector: method selector
			               category: method protocolName
			               timeStamp: ''
			               source: method sourceCode ].
	paths := { Path from: 'a/b/c'. Path from: 'ab/abc/a/b'. Path from: '/'. FileSystem workingDirectory path. Path from: (self randomWideString: 10) }.
	expected := (definitions collect: [ :each |
		             | hash |
		             hash := self reference: each classIsMeta asString from: 0.
		             hash := self reference: each source from: hash.
		             hash := self reference: each category from: hash.
		             self reference: each className from: hash ]) , (paths collect: [ :each |
		             | hash |
		             hash := each class identityHash.
		             1 to: each size do: [ :index | hash := self reference: (each at: index) from: hash ].
		             hash ]).
	self assert: (definitions collect: [ :each | each hash ]) , (paths collect: [ :each | each hash ]) equals: expected.
	self assert: (self pharo: [ (definitions collect: [ :each | each hash ]) , (paths collect: [ :each | each hash ]) ]) equals: expected
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testSwitch [
	"VMPrimitiveStringOverrides minimum, the global variable VMPrimitiveStringHashMinimum: SmallInteger maxVal (Pharo's code for every string) while hidden, then 3 on Cog and 1 elsewhere when the VM has the primitive, SmallInteger maxVal without it"

	self assert: (VMPrimitiveStringOverrides minimumHidden: true plugin: true cogit: true) equals: SmallInteger maxVal.
	self assert: (VMPrimitiveStringOverrides minimumHidden: true plugin: true cogit: false) equals: SmallInteger maxVal.
	self assert: (VMPrimitiveStringOverrides minimumHidden: false plugin: false cogit: true) equals: SmallInteger maxVal.
	self assert: (VMPrimitiveStringOverrides minimumHidden: false plugin: false cogit: false) equals: SmallInteger maxVal.
	self assert: (VMPrimitiveStringOverrides minimumHidden: false plugin: true cogit: true) equals: 3.
	self assert: (VMPrimitiveStringOverrides minimumHidden: false plugin: true cogit: false) equals: 1.
	self assert: (self pharo: [ VMPrimitiveStringOverrides minimum ]) equals: SmallInteger maxVal.
	self assert: VMPrimitiveStringOverrides minimum equals: (VMPrimitiveStringOverrides
			 minimumHidden: false
			 plugin: VMPrimitiveStringOverrides hasStringHash
			 cogit: Smalltalk vm isRunningCogit).
	self assert: VMPrimitiveStringOverrides minimum equals: (Smalltalk globals at: #VMPrimitiveStringHashMinimum).
	VMPrimitiveStringOverrides hasStringHash ifFalse: [ ^ self skip: 'the VM has no MiscPrimitivePlugin with primitiveStringHash' ].
	self assert: (VMPrimitiveStringOverrides primStringHash: 'abc' initialHash: 13312) equals: 238630446.
	self assert: VMPrimitiveStringOverrides minimum equals: (Smalltalk vm isRunningCogit
			 ifTrue: [ 3 ]
			 ifFalse: [ 1 ])
]
