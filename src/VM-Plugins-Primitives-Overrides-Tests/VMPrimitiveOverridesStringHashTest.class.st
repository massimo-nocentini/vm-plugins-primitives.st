"
I check the override of `String class>>#stringHash:initialHash:`: its answer, or the class of its error, is the answer of Pharo's code, which the same override runs with `VMPrimitiveOverrides hidden: true`, on random ByteStrings of every length from 0 to 2,000 whose bytes take all 256 values, on strings of only 0 and only 255 bytes, from initial hashes of every range (0, the bounds of 28 and 32 bits, negative ones, `SmallInteger maxVal` and `minVal`, random SmallIntegers of both signs, LargeIntegers, where the primitive is not called, and objects that are not integers, where both raise the same error), on every ByteSymbol and WideSymbol of the image and the ByteStrings and WideStrings it holds, on WideStrings, ByteArrays and Arrays of integers, which keep Pharo's code, and through the methods of Pharo that call it (`MCMethodDefinition>>#hash`, `Path>>#hash`). It also checks that `String>>#hash` and the hash of Symbols are unchanged. Without the `MiscPrimitivePlugin`'s `primitiveStringHash` the comparisons skip.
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
VMPrimitiveOverridesStringHashTest >> assertHashOf: aString from: speciesHash [
	"String stringHash: aString initialHash: speciesHash answers, or raises, what Pharo's code does"

	| pharo |
	pharo := self pharo: [ self answerOf: [ String stringHash: aString initialHash: speciesHash ] ].
	self assert: (self answerOf: [ String stringHash: aString initialHash: speciesHash ]) equals: pharo
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> assertStrings: strings from: hashes [
	"The answers for every string of strings and every initial hash of hashes are those of Pharo's code, compared in two passes of the whole collection so that the switch is set twice"

	| pharo |
	pharo := self pharo: [ strings collect: [ :each | hashes collect: [ :hash | String stringHash: each initialHash: hash ] ] ].
	strings with: pharo do: [ :each :answers |
		hashes with: answers do: [ :hash :answer |
			(String stringHash: each initialHash: hash) = answer ifFalse: [
				self fail: 'the hash of a ' , each class name , ' of size ' , each size printString , ' from ' , hash printString ] ] ]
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

{ #category : 'running' }
VMPrimitiveOverridesStringHashTest >> setUp [

	super setUp.
	random := Random seed: 28657
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> skipWithoutPlugin [

	VMPrimitiveOverrides hasStringHash ifFalse: [ self skip: 'the VM has no MiscPrimitivePlugin with primitiveStringHash' ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testAllLengths [
	"Random ByteStrings of every length from 0 to 2,000, each from 6 initial hashes taken in turn from initialHashes, and those of the lengths 0 to 64 from all of them"

	| hashes strings |
	self skipWithoutPlugin.
	hashes := self initialHashes.
	strings := (0 to: 2000) collect: [ :size | self randomByteString: size ].
	self assertStrings: (strings first: 65) from: hashes.
	strings doWithIndex: [ :each :index |
		self assertStrings: { each } from: ((0 to: 5) collect: [ :k | hashes at: index * 7 + k \\ hashes size + 1 ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testExtremeBytes [
	"Strings of only 0 bytes and only 255 bytes, of sizes around the powers of two, and every single byte"

	| strings |
	self skipWithoutPlugin.
	strings := OrderedCollection new.
	#( 0 1 2 3 7 8 9 15 16 17 255 256 257 1023 1024 1025 4096 65537 ) do: [ :size |
		strings add: (ByteString new: size withAll: (Character value: 0)).
		strings add: (ByteString new: size withAll: (Character value: 255)) ].
	0 to: 255 do: [ :byte | strings add: (String with: (Character value: byte)) ].
	self assertStrings: strings from: self initialHashes
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testHashesUnchanged [
	"String>>#hash and Symbol>>#hash send ByteString class>>#stringHash:initialHash:, which is Pharo's: they agree with the override, and every Symbol of the image is where its hash puts it in the table of Symbols"

	| wide |
	self assert: (ByteString class >> #stringHash:initialHash:) package name equals: 'Collections-Strings'.
	self assert: (String class >> #stringHash:initialHash:) package name equals: 'VM-Plugins-Primitives-Overrides'.
	#( '' 'a' 'stringHash:initialHash:' #yourself #+ ) do: [ :each |
		self assert: each hash equals: (self pharo: [ String stringHash: each initialHash: 13312 ]).
		self assert: each hash equals: (String stringHash: each initialHash: 13312) ].
	wide := self randomWideString: 100.
	self assert: wide hash equals: (self pharo: [ wide hash ]).
	Symbol allSymbols do: [ :each | self assert: each asString asSymbol == each ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testImageStrings [
	"Every ByteSymbol and WideSymbol of the image, and the ByteStrings and WideStrings it holds, from the initial hashes of Pharo's callers (0, 13312) and two others"

	| strings |
	self skipWithoutPlugin.
	strings := OrderedCollection new.
	strings addAll: Symbol allSymbols.
	strings addAll: (ByteString allInstances first: (ByteString allInstances size min: 20000)).
	strings addAll: WideString allInstances.
	self assertStrings: strings asArray from: #( 0 13312 -1 16r123456789AB )
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testNotSmallIntegerInitialHashes [
	"LargeIntegers, where the override does not call the primitive, and objects that are not integers, where both raise the same error"

	| strings |
	self skipWithoutPlugin.
	strings := { ''. 'a'. self randomByteString: 300. #yourself. self randomWideString: 30 }.
	{ SmallInteger maxVal + 1. SmallInteger minVal - 1. 1 bitShift: 64. (1 bitShift: 64) negated. (1 bitShift: 100) + 5. (1 bitShift: 100) negated - 5. nil. 1.5. 1/2. '3'. $a } do: [ :hash |
		strings do: [ :each | self assertHashOf: each from: hash ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testOtherClasses [
	"WideStrings, WideSymbols, ByteArrays, Arrays and Intervals of integers, and objects that are not collections keep Pharo's code: the same answers or the same errors"

	| objects |
	self skipWithoutPlugin.
	objects := OrderedCollection new.
	#( 0 1 2 30 300 ) do: [ :size |
		objects add: (self randomWideString: size).
		objects add: ((self randomByteString: size) asByteArray).
		objects add: ((1 to: size) collect: [ :each | (random nextInteger: 16r40000000) - 1 ]) ].
	objects add: (self randomWideString: 20) asSymbol.
	objects add: (1 to: 10).
	objects add: (Text fromString: 'abc').
	objects add: Object new.
	objects add: nil.
	objects add: 3.
	#( 0 13312 -1 ) do: [ :hash | objects do: [ :each | self assertHashOf: each from: hash ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testPharoCallers [
	"MCMethodDefinition>>#hash and Path>>#hash, which call String class>>#stringHash:initialHash:, answer what they answer with Pharo's code"

	| definitions paths pharo |
	self skipWithoutPlugin.
	definitions := ((Object methods first: 50) , (String class methods first: 10)) collect: [ :method |
		               MCMethodDefinition
			               className: method methodClass instanceSide name
			               classIsMeta: method methodClass isMeta
			               selector: method selector
			               category: method protocolName
			               timeStamp: ''
			               source: method sourceCode ].
	paths := { Path from: 'a/b/c'. Path from: '/'. FileSystem workingDirectory path. Path from: (self randomWideString: 10) }.
	pharo := self pharo: [ (definitions collect: [ :each | each hash ]) , (paths collect: [ :each | each hash ]) ].
	self assert: (definitions collect: [ :each | each hash ]) , (paths collect: [ :each | each hash ]) equals: pharo
]
