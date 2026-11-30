"
I check the override of `String class>>#stringHash:initialHash:` (package `VM-Plugins-Primitives-Overrides-StringHash`) and Pharo's code that the package puts in `WideString class` and `WideSymbol class`. Every answer is compared with two others: that of `reference:from:`, my own loop (the arithmetic of the primitive in Smalltalk: the low 28 bits of (hash + element) * 16r19660D), and that of `pharo:from:`, Pharo's code of the method (`pharoSource`, the same in Pharo 12 to 15) compiled for `String class` but not installed. Every error is compared too: its class with that of `reference:from:`, its class and its text with that of Pharo's code. Some answers are compared with constants answered by Pharo's code in a fresh image (`testKnownAnswers`).

The inputs: random ByteStrings and ByteSymbols of every length from 0 to 2,000 whose bytes take all 256 values, random WideStrings and WideSymbols of every length from 0 to 300 (code points up to 16r10FFFF, and words up to 16rFFFFFFFF), strings of only 0 and only 255 bytes, from initial hashes of every range (0, the bounds of 28 and 32 bits, negative ones, `SmallInteger maxVal` and `minVal`, random SmallIntegers of both signs, LargeIntegers, and objects that are not integers, where every way raises the same error); every ByteSymbol and WideSymbol of the image and the ByteStrings and WideStrings it holds; WideStrings, ByteArrays, Arrays, a subclass of ByteString whose `size` is not its number of bytes, and other objects, which keep Pharo's code; objects whose `size` answers what is not a SmallInteger (`VMPrimitiveOverridesSized`); `String>>#hash` of WideStrings and WideSymbols; other receivers than `String` (`Symbol`, and `ByteString`, `WideString` and `WideSymbol` running the override); and the methods of Pharo that send it to `String` (`MCMethodDefinition>>#hash`, `Path>>#hash`). `testMessages` compares, besides the answers, the messages that the override and Pharo's code send to the string, to its size and to the initial hash (`VMPrimitiveOverridesRecorder`), and to objects that answer another class to `class` (`VMPrimitiveOverridesImpostor`). `testWithoutByteStringMethod` removes `ByteString class>>#stringHash:initialHash:`, which the fast path sends, and checks that the override still answers, without calling itself again.

I also check that the three methods hold Pharo's code, the override with its fast paths in their places (`testPharoCode`), and that they read no variable and send no method of this repository (`testSelfContained`): Monticello hashes its definitions through the override while it loads, before it initializes any class, so a variable that an initialization sets would be undeclared when the override first runs. Without the `MiscPrimitivePlugin`'s `primitiveStringHash`, `ByteString class>>#stringHash:initialHash:` runs its own copy of the loop and every comparison still holds.
"
Class {
	#name : 'VMPrimitiveOverridesStringHashTest',
	#superclass : 'TestCase',
	#instVars : [
		'random',
		'pharoMethod'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> answerAndLogOf: aBlock [
	"{ the answer of answerOf:. the selectors logged while aBlock ran }: aBlock takes the log"

	| log answer |
	log := OrderedCollection new.
	answer := self answerOf: [ aBlock value: log ].
	^ { answer. log asArray }
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> answerOf: aBlock [
	"{ #value. the answer } or { #error. the class of the error. its text }"

	^ [ { #value. aBlock value } ]
		  on: Error
		  do: [ :error | { #error. error class. error messageText asString } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> assertHashOf: anObject from: speciesHash [
	"String stringHash: anObject initialHash: speciesHash answers what Pharo's code and reference:from: answer, or raises an error of the class and the text of that of Pharo's code, and of the class of that of reference:from:"

	| answer pharo reference |
	answer := self answerOf: [ String stringHash: anObject initialHash: speciesHash ].
	pharo := self answerOf: [ self pharo: anObject from: speciesHash ].
	reference := self answerOf: [ self reference: anObject from: speciesHash ].
	self assert: answer equals: pharo.
	self assert: (answer first: 2) equals: (reference first: 2)
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> assertStrings: strings from: hashes [
	"The answers of the override for every string of strings and every initial hash of hashes are those of reference:from: and of Pharo's code"

	strings do: [ :each |
		hashes do: [ :hash |
			| answer |
			answer := String stringHash: each initialHash: hash.
			(answer = (self reference: each from: hash) and: [ answer = (self pharo: each from: hash) ]) ifFalse: [
				self fail: 'the hash of a ' , each class name , ' of size ' , each size printString , ' from ' , hash printString ] ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesStringHashTest >> codeLinesOf: aSource [
	"The lines of aSource without its first one (the selector and the arguments), its empty ones and its comment of my packages"

	^ (aSource lines allButFirst reject: [ :line |
		   | trimmed |
		   trimmed := line trimBoth.
		   trimmed isEmpty or: [ (trimmed beginsWith: '"Override of Pharo''s method') or: [ trimmed beginsWith: '"Pharo''s code of' ] ] ]) asArray
]

{ #category : 'data' }
VMPrimitiveOverridesStringHashTest >> fastPathLines [
	"The lines of the override between the unrolled loops and Pharo's loop, without their indentation"

	^ #( 'stringClass := MirrorPrimitives classOf: aString.'
	     '((stringClass == ByteString or: [ stringClass == ByteSymbol or: [ stringClass == WideString or: [ stringClass == WideSymbol ] ] ])'
	     'and: [ (MirrorPrimitives classOf: hash) == SmallInteger ]) ifTrue: ['
	     '(self == String and: [ stringClass == ByteString or: [ stringClass == ByteSymbol ] ]) ifTrue: ['
	     '^ ByteString stringHash: aString initialHash: hash ].'
	     '16r3FFFFFFF + 1 == 16r40000000 ifTrue: ['
	     '1 to: stringSize do: [ :pos | hash := hash + (aString basicAt: pos) * 16r19660D bitAnd: 16rFFFFFFF ].'
	     '^ hash ] ].' )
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
VMPrimitiveOverridesStringHashTest >> pharo: anObject from: speciesHash [
	"What Pharo's String class>>#stringHash:initialHash: answers"

	^ pharoMethod valueWithReceiver: String arguments: { anObject. speciesHash }
]

{ #category : 'data' }
VMPrimitiveOverridesStringHashTest >> pharoSource [
	"The source of String class>>#stringHash:initialHash: in a fresh image of Pharo 12, 13, 14 and 15"

	^ 'stringHash: aString initialHash: speciesHash
	| stringSize hash low |
	stringSize := aString size.
	hash := speciesHash bitAnd: 16rFFFFFFF.
	1 to: stringSize do: [:pos |
		hash := hash + (aString basicAt: pos).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
	].
	^ hash'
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
	"The hash that Pharo's String class>>#stringHash:initialHash: answers, computed another way: the arithmetic of the primitive, the low 28 bits of (hash + element) * 16r19660D for each element, from the low 28 bits of speciesHash. It reads aString as Pharo's code does (size, basicAt:), so that it raises errors of the same classes"

	| hash |
	hash := speciesHash bitAnd: 16rFFFFFFF.
	1 to: aString size do: [ :index | hash := hash + (aString basicAt: index) * 16r19660D bitAnd: 16rFFFFFFF ].
	^ hash
]

{ #category : 'running' }
VMPrimitiveOverridesStringHashTest >> setUp [

	super setUp.
	random := Random seed: 28657.
	pharoMethod := String class compiler
		               source: self pharoSource;
		               compile
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testAllLengths [
	"Random ByteStrings and ByteSymbols of every length from 0 to 2,000, each from 6 initial hashes taken in turn from initialHashes, and those of the lengths 0 to 64 from all of them (the unrolled sizes 1 to 3 and the first sizes of the fast paths among them)"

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
	"Strings of only 0 bytes and only 255 bytes, of sizes around the powers of two, and every single byte and every pair of bytes 0, 1, 127, 128, 254 and 255"

	| strings edges |
	strings := OrderedCollection new.
	#( 0 1 2 3 7 8 9 15 16 17 255 256 257 1023 1024 1025 4096 65537 ) do: [ :size |
		strings add: (ByteString new: size withAll: (Character value: 0)).
		strings add: (ByteString new: size withAll: (Character value: 255)) ].
	0 to: 255 do: [ :byte | strings add: (String with: (Character value: byte)) ].
	edges := #( 0 1 127 128 254 255 ) collect: [ :byte | Character value: byte ].
	edges do: [ :first | edges do: [ :second | strings add: (String with: first with: second) ] ].
	self assertStrings: strings from: self initialHashes
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testHashesUnchanged [
	"String>>#hash of ByteStrings and ByteSymbols sends ByteString class>>#stringHash:initialHash:, which is Pharo's; that of WideStrings and WideSymbols the copy of Pharo's code in their class: they answer reference:from: and Pharo's code from 13312, also with VMPrimitiveOverrides hidden: true, which does not switch the override, and every Symbol of the image is where its hash puts it in the table of Symbols"

	| strings |
	strings := OrderedCollection new.
	strings addAll: #( '' 'a' 'ab' 'abc' 'stringHash:initialHash:' #yourself #+ #ab ).
	#( 0 1 2 3 5 20 100 ) do: [ :size |
		strings add: (self randomWideString: size).
		strings add: (self randomWideString: size) asSymbol ].
	strings do: [ :each |
		self assert: each hash equals: (self reference: each from: 13312).
		self assert: each hash equals: (self pharo: each from: 13312) ].
	VMPrimitiveOverrides hidden: true.
	[ strings do: [ :each | self assert: each hash equals: (self reference: each from: 13312) ] ] ensure: [ VMPrimitiveOverrides hidden: false ].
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
	"Answers of Pharo's code in a fresh Pharo 15 image (String stringHash:initialHash: and ByteString stringHash:initialHash:), for the override, also with VMPrimitiveOverrides hidden: true, Pharo's code, reference:from:, ByteString's primitive and the copies in WideString class and WideSymbol class"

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
		VMPrimitiveOverrides hidden: true.
		[ self assert: (String stringHash: string initialHash: hash) equals: each third ] ensure: [ VMPrimitiveOverrides hidden: false ].
		self assert: (self pharo: string from: hash) equals: each third.
		self assert: (self reference: string from: hash) equals: each third.
		self assert: (string class stringHash: string initialHash: hash) equals: each third.
		self assert: (string asSymbol class stringHash: string initialHash: hash) equals: each third.
		self assert: (WideString stringHash: string initialHash: hash) equals: each third.
		self assert: (WideSymbol stringHash: string initialHash: hash) equals: each third ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testMessages [
	"The override sends to the string, to its size and to the initial hash the messages that Pharo's code sends them, in the same order, and no other, and it answers, or raises, the same: objects that answer another class to class (ByteString, ByteSymbol, WideString, WideSymbol, String or Object) and a size that grows at each size or not (VMPrimitiveOverridesImpostor); strings of 0 to 30 elements, sizes (0 to 6, nil, a Fraction, a Point) and initial hashes (SmallIntegers, a LargeInteger, nil) that record what they receive (VMPrimitiveOverridesRecorder); a size of nil whose MessageNotUnderstood is resumed with false, and Arrays of Points and Floats, which take Pharo's loop, whose MessageNotUnderstood (bitAnd:) are resumed with 7: the errors are signalled as many times as with Pharo's code, and the answers are the same"

	| strings count pharoCount answer pharoAnswer |
	{ ByteString. ByteSymbol. WideString. WideSymbol. String. Object } do: [ :claimed |
		#( 0 1 2 3 4 5 30 ) do: [ :size |
			#( 0 1 ) do: [ :step |
				#( 0 13312 ) do: [ :hash |
					self
						assert: (self answerAndLogOf: [ :log | String stringHash: (VMPrimitiveOverridesImpostor claiming: claimed size: size step: step log: log) initialHash: hash ])
						equals: (self answerAndLogOf: [ :log | self pharo: (VMPrimitiveOverridesImpostor claiming: claimed size: size step: step log: log) from: hash ]) ] ] ] ].
	{ 0. 1. 2. 3. 4. 5. 6. nil. 5 / 2. 3 @ 3 } do: [ :size |
		#( 0 13312 ) do: [ :hash |
			self
				assert: (self answerAndLogOf: [ :log | String stringHash: (VMPrimitiveOverridesSized size: (VMPrimitiveOverridesRecorder on: size log: log)) initialHash: hash ])
				equals: (self answerAndLogOf: [ :log | self pharo: (VMPrimitiveOverridesSized size: (VMPrimitiveOverridesRecorder on: size log: log)) from: hash ]) ] ].
	strings := OrderedCollection new.
	#( 0 1 2 3 4 5 8 30 ) do: [ :size |
		strings add: (self randomByteString: size).
		strings add: (self randomWideString: size) ].
	strings do: [ :string |
		#( 0 13312 -1 ) do: [ :hash |
			self
				assert: (self answerAndLogOf: [ :log | String stringHash: (VMPrimitiveOverridesRecorder on: string log: log) initialHash: hash ])
				equals: (self answerAndLogOf: [ :log | self pharo: (VMPrimitiveOverridesRecorder on: string log: log) from: hash ]) ].
		{ 0. 13312. 16r123456789AB. nil } do: [ :hash |
			self
				assert: (self answerAndLogOf: [ :log | String stringHash: string initialHash: (VMPrimitiveOverridesRecorder on: hash log: log) ])
				equals: (self answerAndLogOf: [ :log | self pharo: string from: (VMPrimitiveOverridesRecorder on: hash log: log) ]) ] ].
	count := 0.
	answer := [ String stringHash: (VMPrimitiveOverridesSized size: nil) initialHash: 0 ]
		          on: MessageNotUnderstood
		          do: [ :error |
			          count := count + 1.
			          error resume: false ].
	pharoCount := 0.
	pharoAnswer := [ self pharo: (VMPrimitiveOverridesSized size: nil) from: 0 ]
		               on: MessageNotUnderstood
		               do: [ :error |
			               pharoCount := pharoCount + 1.
			               error resume: false ].
	self assert: { answer. count } equals: { pharoAnswer. pharoCount }.
	{ (1 to: 5) collect: [ :each | each @ each ]. (1 to: 5) collect: [ :each | each + 0.5 ]. #( 1 2 3 4 5 ) } do: [ :array |
		count := 0.
		answer := [ String stringHash: array initialHash: 13312 ]
			          on: MessageNotUnderstood
			          do: [ :error |
				          count := count + 1.
				          error resume: 7 ].
		pharoCount := 0.
		pharoAnswer := [ self pharo: array from: 13312 ]
			               on: MessageNotUnderstood
			               do: [ :error |
				               pharoCount := pharoCount + 1.
				               error resume: 7 ].
		self assert: { answer. count } equals: { pharoAnswer. pharoCount } ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testNotSmallIntegerInitialHashes [
	"LargeIntegers, whose low 28 bits the override passes to the primitive, and objects that are not integers, where the override raises the error of Pharo's code"

	| strings |
	strings := { ''. 'a'. 'ab'. 'abc'. self randomByteString: 300. #yourself. #ab. self randomWideString: 30 }.
	{ SmallInteger maxVal + 1. SmallInteger minVal - 1. 1 bitShift: 64. (1 bitShift: 64) negated. (1 bitShift: 100) + 5. (1 bitShift: 100) negated - 5. nil. 1.5. 1/2. '3'. $a. Object new } do: [ :hash |
		strings do: [ :each | self assertHashOf: each from: hash ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testOddSizes [
	"Objects whose size is not a SmallInteger, or whose size is not their number of bytes: the override answers, or raises, what Pharo's code does, whatever the initial hash. The override compares the size only with ==, which sends nothing, so an object whose size answers a Point, nil, a String or an Array makes both raise the same error, or answer the same; testMessages checks that no other message reaches them"

	| objects subclass |
	objects := OrderedCollection new.
	{ 3 @ 3. 1 @ 5. nil. '5'. '2'. 'abc'. #( 1 2 ). #( 3 ). 2.5. 0.5. 5 / 2. -1. 0. 1. 2. 3. 17. Object new } do: [ :size |
		objects add: (VMPrimitiveOverridesSized size: size) ].
	subclass := ByteString newAnonymousSubclass.
	subclass addSelectorSilently: #size withMethod: (subclass compiler
			 source: 'size ^ super size - 1 max: 0';
			 compile).
	#( 0 1 2 3 4 30 ) do: [ :size |
		objects add: ((subclass new: size) replaceFrom: 1 to: size with: (self randomByteString: size) startingAt: 1; yourself) ].
	{ 0. 13312. -1. SmallInteger maxVal + 1. nil. 1.5 } do: [ :hash |
		objects do: [ :each |
			self
				assert: (self answerOf: [ String stringHash: each initialHash: hash ])
				equals: (self answerOf: [ self pharo: each from: hash ]) ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testOtherClasses [
	"WideStrings, WideSymbols, ByteArrays, Arrays and Intervals of integers, and objects that are not collections keep Pharo's code: the same answers or the same errors, from String, WideString class and WideSymbol class"

	| objects |
	objects := OrderedCollection new.
	#( 0 1 2 3 30 300 ) do: [ :size |
		objects add: (self randomWideString: size).
		objects add: (self randomWideString: size) asSymbol.
		objects add: (self randomByteString: size) asByteArray.
		objects add: ((1 to: size) collect: [ :each | (random nextInteger: 16r40000000) - 1 ]) ].
	objects add: (1 to: 10).
	objects add: (Text fromString: 'abc').
	objects add: Object new.
	objects add: nil.
	objects add: 3.
	#( 0 13312 -1 ) do: [ :hash |
		objects do: [ :each |
			| pharo |
			self assertHashOf: each from: hash.
			pharo := self answerOf: [ self pharo: each from: hash ].
			self assert: (self answerOf: [ WideString stringHash: each initialHash: hash ]) equals: pharo.
			self assert: (self answerOf: [ WideSymbol stringHash: each initialHash: hash ]) equals: pharo ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testOtherReceivers [
	"Symbol, which inherits the override, and the override run with ByteString, WideString and WideSymbol as receivers (as when their class has no method of its own) answer reference:from: and Pharo's code for ByteStrings, ByteSymbols, WideStrings and WideSymbols of 0 to 70 elements from every initial hash: only String takes ByteString's primitive, the others the shorter loop"

	| method strings |
	method := String class >> #stringHash:initialHash:.
	strings := OrderedCollection new.
	0 to: 70 do: [ :size |
		strings add: (self randomByteString: size).
		strings add: (self randomWideString: size) ].
	strings addAll: (strings collect: [ :each | each asSymbol ]).
	strings do: [ :string |
		self initialHashes do: [ :hash |
			| expected |
			expected := self pharo: string from: hash.
			self assert: (self reference: string from: hash) equals: expected.
			self assert: (Symbol stringHash: string initialHash: hash) equals: expected.
			{ ByteString. WideString. WideSymbol } do: [ :receiver |
				self assert: (method valueWithReceiver: receiver arguments: { string. hash }) equals: expected ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testPharoCallers [
	"MCMethodDefinition>>#hash and Path>>#hash, which send String stringHash:initialHash:, answer what reference:from: computes from their strings; Path>>#hash of segments of 0 to 3 bytes and of WideStrings too"

	| definitions paths expected |
	definitions := ((Object methods first: 50) , (String class methods first: 10)) collect: [ :method |
		               MCMethodDefinition
			               className: method methodClass instanceSide name
			               classIsMeta: method methodClass isMeta
			               selector: method selector
			               category: method protocolName
			               timeStamp: ''
			               source: method sourceCode ].
	paths := { Path from: 'a/b/c'. Path from: 'ab/abc/a/b'. Path from: '/'. FileSystem workingDirectory path. Path from: (self randomWideString: 10). Path withAll: { self randomWideString: 1. self randomWideString: 2. self randomWideString: 3. 'abc' } }.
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
	self assert: (definitions collect: [ :each | each hash ]) , (paths collect: [ :each | each hash ]) equals: expected
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testPharoCode [
	"WideString class>>#stringHash:initialHash: and WideSymbol class>>#stringHash:initialHash: hold Pharo's code without a change. The override holds it too, every line compared without its indentation: Pharo's temporaries and stringClass, Pharo's first two statements, 0 elements answering hash, the body of Pharo's loop unrolled for 1, 2 and 3 elements (basicAt: 1, 2, 3 in the place of basicAt: pos), the fast paths (fastPathLines), and Pharo's loop and its answer"

	| pharo body unrolled expected override |
	pharo := self codeLinesOf: self pharoSource.
	self assert: (self codeLinesOf: (WideString class >> #stringHash:initialHash:) sourceCode) equals: pharo.
	self assert: (self codeLinesOf: (WideSymbol class >> #stringHash:initialHash:) sourceCode) equals: pharo.
	pharo := pharo collect: [ :each | each trimBoth ].
	self assert: (pharo at: 4) equals: '1 to: stringSize do: [:pos |'.
	self assert: (pharo at: 9) equals: '].'.
	body := pharo copyFrom: 5 to: 8.
	unrolled := [ :count |
		(1 to: count) inject: #(  ) into: [ :lines :index |
			lines , (body collect: [ :line | line copyReplaceAll: 'basicAt: pos' with: 'basicAt: ' , index printString ]) ] ].
	expected := OrderedCollection new.
	expected add: '| stringSize hash low stringClass |'.
	expected addAll: (pharo copyFrom: 2 to: 3).
	expected add: 'stringSize == 0 ifTrue: [ ^ hash ].'.
	1 to: 3 do: [ :count |
		expected add: 'stringSize == ' , count printString , ' ifTrue: ['.
		expected addAll: (unrolled value: count).
		expected add: '^ hash ].' ].
	expected addAll: self fastPathLines.
	expected addAll: (pharo allButFirst: 3).
	override := (self codeLinesOf: (String class >> #stringHash:initialHash:) sourceCode) collect: [ :each | each trimBoth ].
	self assert: override equals: expected asArray
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testSelfContained [
	"The override and the copies of Pharo's code are the only methods of VM-Plugins-Primitives-Overrides-StringHash, which defines no class; the variables they read are globals of Pharo, classes of Pharo's packages (no variable is undeclared, none is of this repository), and every message they send has an implementor in Pharo's packages (the override sends no class: it reads classes with Pharo's MirrorPrimitives class>>#classOf:, primitive 111): they work as soon as they are compiled, whatever is loaded with them, before them or after them, as in one load of Monticello, which hashes its definitions through the override before it initializes any class (Iceberg's Load), or after an older version of the other packages is loaded"

	| package methods |
	package := PackageOrganizer default packageNamed: 'VM-Plugins-Primitives-Overrides-StringHash'.
	self assert: package definedClasses isEmpty.
	methods := { String class >> #stringHash:initialHash:. WideString class >> #stringHash:initialHash:. WideSymbol class >> #stringHash:initialHash: }.
	self assert: (package extensionMethods collect: [ :each | each methodClass name , '>>' , each selector ]) asSet equals: (methods collect: [ :each | each methodClass name , '>>' , each selector ]) asSet.
	methods do: [ :method |
		self assert: method package name equals: 'VM-Plugins-Primitives-Overrides-StringHash'.
		(method literals select: [ :each | each isVariableBinding ]) do: [ :binding |
			self assert: (Smalltalk globals associationAt: binding key ifAbsent: [ nil ]) == binding.
			self assert: binding value isClass.
			self deny: (binding value package name beginsWith: 'VM-Plugins-Primitives') ].
		method messages do: [ :selector |
			self assert: (Smalltalk allClassesAndTraits anySatisfy: [ :class |
					 { class instanceSide. class classSide } anySatisfy: [ :behavior |
						 (behavior includesSelector: selector) and: [ ((behavior >> selector) package name beginsWith: 'VM-Plugins-Primitives') not ] ] ]) ] ].
	self assert: ((String class >> #stringHash:initialHash:) literals select: [ :each | each isVariableBinding ]) asSet equals: ({ #ByteString. #ByteSymbol. #WideString. #WideSymbol. #SmallInteger. #String. #MirrorPrimitives } collect: [ :each | Smalltalk globals associationAt: each ]) asSet.
	self deny: ((String class >> #stringHash:initialHash:) messages includes: #class).
	self assert: (MirrorPrimitives class >> #classOf:) package name equals: 'ReflectionMirrors-Primitives'.
	self assert: (MirrorPrimitives class >> #classOf:) primitive equals: 111.
	self assert: (ByteString class >> #stringHash:initialHash:) package name equals: 'Collections-Strings'.
	self assert: (ByteString class >> #stringHash:initialHash:) primitive equals: 117
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testWideStrings [
	"Random WideStrings of every length from 0 to 300 and WideSymbols of 0 to 39, and WideStrings whose words are all 0, 16r10FFFF, 16r7FFFFFFF or 16rFFFFFFFF, from initial hashes of every range: the shorter loop of the override answers what Pharo's code and reference:from: answer"

	| hashes strings |
	hashes := self initialHashes.
	strings := (0 to: 300) collect: [ :size | self randomWideString: size ].
	self assertStrings: strings from: (hashes first: 12) , (hashes last: 6).
	self assertStrings: ((strings first: 40) collect: [ :each | each asSymbol ]) from: hashes.
	#( 0 16r10FFFF 16r7FFFFFFF 16rFFFFFFFF ) do: [ :word |
		#( 1 2 3 4 5 17 100 ) do: [ :size |
			| string |
			string := WideString new: size.
			1 to: size do: [ :index | string basicAt: index put: word ].
			self assertStrings: { string } from: hashes ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesStringHashTest >> testWithoutByteStringMethod [
	"Without ByteString class>>#stringHash:initialHash:, the send of the fast path reaches the override again, with ByteString as receiver, which then takes the shorter loop instead of calling itself again: the answers are Pharo's. The hashes run in a process of their own, stopped after half a second at most, so that a method that calls itself without an end fails the test instead of filling the memory; the method is put back, and the caches flushed, in any case"

	| method strings expected answers process |
	method := ByteString class >> #stringHash:initialHash:.
	strings := ((0 to: 20) , #( 64 300 )) collect: [ :size | self randomByteString: size ].
	expected := strings collect: [ :each | self pharo: each from: 13312 ].
	[
	ByteString class methodDict removeKey: #stringHash:initialHash:.
	#stringHash:initialHash: flushCache.
	process := [ answers := strings collect: [ :each | String stringHash: each initialHash: 13312 ] ] forkAt: Processor userBackgroundPriority.
	50 timesRepeat: [ answers ifNil: [ (Delay forMilliseconds: 10) wait ] ] ] ensure: [
		process ifNotNil: [ process terminate ].
		ByteString class methodDict at: #stringHash:initialHash: put: method.
		#stringHash:initialHash: flushCache ].
	self assert: (ByteString class >> #stringHash:initialHash:) identicalTo: method.
	self assert: answers equals: expected
]
