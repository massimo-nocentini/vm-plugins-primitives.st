"
I check the override of `Integer>>#gcd:` (the gcd of a LargeInteger receiver): for every pair of my integers, both orders, the answer and its class are those of Pharo's code, which the same override runs with `VMPrimitiveOverrides hidden: true`, and so are the errors; the override answers an operand itself exactly when Pharo's code does (`gcd: 0`, a multiple, an equal Integer: the operand of the smaller magnitude, the argument for equal ones, when it is a LargePositiveInteger). Both paths of the override run on every VM: the primitive, and Euclid's steps that Cog takes for a receiver of 8 bytes and a SmallInteger (`testSmallPaths` sets `gcdSmallBytes` to 8 and to 0). My integers: zero, one, the SmallIntegers and LargeIntegers around `SmallInteger maxVal`, `minVal`, 2^62, 2^64 and 2^128 of both signs, factorials, Fibonacci numbers (all quotients 1), powers of two times odd numbers, random ones of 30 to 50,000 bits, with and without a common factor, and exact multiples with large quotients (factorials, the division step of Burnikel & Ziegler); also Fractions, Floats and unnormalized LargeIntegers as receiver or argument, where the primitive fails and Pharo's code answers. Without the `primDigitGcd` primitive the override always runs Pharo's code, and the comparisons skip.
"
Class {
	#name : 'VMPrimitiveOverridesGcdTest',
	#superclass : 'TestCase',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesGcdTest >> answerOf: aBlock [
	"{ #value. the answer. its class } or { #error. the class of the error }"

	^ [
	  | answer |
	  answer := aBlock value.
	  {
		  #value.
		  answer.
		  answer class } ]
		  on: Error
		  do: [ :error | {
				  #error.
				  error class } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesGcdTest >> assertGcdOf: x and: y [
	"x gcd: y answers, with the primitive, what Pharo's code answers; the same object when Pharo's is x or y, and x or y only when Pharo's is"

	self assertGcdOf: x and: y smallBytes: nil
]

{ #category : 'helpers' }
VMPrimitiveOverridesGcdTest >> assertGcdOf: x and: y smallBytes: smallBytes [
	"As #assertGcdOf:and:, the override running with gcdSmallBytes set to smallBytes unless it is nil (#pharo: sets it back)"

	| pharo answer |
	pharo := self pharo: [ self answerOf: [ x gcd: y ] ].
	smallBytes ifNotNil: [ VMPrimitiveOverrides classPool at: #GcdSmallBytes put: smallBytes ].
	answer := self answerOf: [ x gcd: y ].
	VMPrimitiveOverrides updateGcd.
	self assert: answer equals: pharo.
	(pharo first = #value and: [ pharo second class ~~ SmallInteger ]) ifTrue: [
		self assert: answer second == x equals: pharo second == x.
		self assert: answer second == y equals: pharo second == y ]
]

{ #category : 'data' }
VMPrimitiveOverridesGcdTest >> fibonacci: n [

	| a b |
	a := 0.
	b := 1.
	n timesRepeat: [ b := a + (a := b) ].
	^ a
]

{ #category : 'data' }
VMPrimitiveOverridesGcdTest >> integers [
	"The integers of the edge cases, both signs"

	| positives |
	positives := OrderedCollection new.
	positives addAll: #( 0 1 2 3 6 7 12 18 1000000007 ).
	positives
		add: SmallInteger maxVal;
		add: SmallInteger maxVal - 1;
		add: SmallInteger maxVal + 1;
		add: SmallInteger maxVal + 2;
		add: SmallInteger maxVal // 3 * 2;
		add: (2 raisedTo: 59);
		add: (2 raisedTo: 60) * 3;
		add: (2 raisedTo: 61);
		add: (2 raisedTo: 62);
		add: (2 raisedTo: 64) - 1;
		add: (2 raisedTo: 64);
		add: (2 raisedTo: 64) + 1;
		add: (2 raisedTo: 128);
		add: (2 raisedTo: 128) - 1;
		add: (2 raisedTo: 200) * 3;
		add: 30 factorial;
		add: 50 factorial;
		add: 100 factorial;
		add: (self fibonacci: 300);
		add: (self fibonacci: 301);
		add: (self fibonacci: 1000).
	^ positives , (positives collect: [ :each | each negated ]) , { SmallInteger minVal. SmallInteger minVal + 1. SmallInteger minVal - 1 }
]

{ #category : 'helpers' }
VMPrimitiveOverridesGcdTest >> pharo: aBlock [

	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: false ]
]

{ #category : 'data' }
VMPrimitiveOverridesGcdTest >> random: random bits: bits [
	"A random positive integer of exactly bits bits"

	| x |
	x := 0.
	bits + 29 // 30 timesRepeat: [ x := (x bitShift: 30) + (random nextInteger: 1073741824) - 1 ].
	^ (x bitAnd: (1 bitShift: bits) - 1) bitOr: (1 bitShift: bits - 1)
]

{ #category : 'running' }
VMPrimitiveOverridesGcdTest >> setUp [

	super setUp.
	VMPrimitiveOverrides hidden: false
]

{ #category : 'running' }
VMPrimitiveOverridesGcdTest >> tearDown [

	VMPrimitiveOverrides hidden: false.
	super tearDown
]

{ #category : 'data' }
VMPrimitiveOverridesGcdTest >> unnormalized [
	"LargeIntegers that the arithmetic of the image never answers: a zero byte on top, or a value that a SmallInteger holds"

	| five big minVal |
	five := LargePositiveInteger new: 8.
	five byteAt: 1 put: 5.
	big := LargePositiveInteger new: 10.
	big byteAt: 9 put: 1.
	minVal := LargeNegativeInteger new: 8.
	minVal byteAt: 8 put: 16r10.
	^ {
		  five.
		  big.
		  minVal.
		  (LargePositiveInteger new: 0) }
]

{ #category : 'tests' }
VMPrimitiveOverridesGcdTest >> testEdgeCases [
	"Every pair of the edge cases, both orders"

	| integers |
	VMPrimitiveOverrides hasGcd ifFalse: [ ^ self skip: 'the VM has no primDigitGcd in its LargeIntegers plugin' ].
	integers := self integers.
	integers do: [ :x | integers do: [ :y | self assertGcdOf: x and: y ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesGcdTest >> testGate [
	"gcd: asks gcdSmallBytes, a class variable, not the session check of #plugins: nil when hidden or without the primitive (no failing call then), 8 on Cog, where Pharo's code is faster for a LargeInteger of at most 8 bytes and a SmallInteger, else 0"

	self assert: ((Integer >> #gcd:) messages includes: #gcdSmallBytes).
	self deny: ((Integer >> #gcd:) messages includes: #hidden).
	VMPrimitiveOverrides hasGcd ifFalse: [ ^ self assert: VMPrimitiveOverrides gcdSmallBytes isNil ].
	self assert: VMPrimitiveOverrides gcdSmallBytes equals: (Smalltalk vm isRunningCogit
			 ifTrue: [ 8 ]
			 ifFalse: [ 0 ]).
	self assert: (self pharo: [ VMPrimitiveOverrides gcdSmallBytes ]) isNil.
	self assert: VMPrimitiveOverrides gcdSmallBytes notNil.
	VMPrimitiveOverrides startUp: true.
	self assert: VMPrimitiveOverrides gcdSmallBytes notNil
]

{ #category : 'tests' }
VMPrimitiveOverridesGcdTest >> testIdentity [
	"An operand that is the gcd is answered itself, as Pharo's code answers it: gcd: 0, gcd: of a multiple (with a small quotient, or a large one, Burnikel & Ziegler's division), gcd: of an equal Integer (the argument)"

	| x y |
	VMPrimitiveOverrides hasGcd ifFalse: [ ^ self skip: 'the VM has no primDigitGcd in its LargeIntegers plugin' ].
	#( 100 1000 50000 ) do: [ :bits |
		x := (2 raisedTo: bits) + 1.
		y := x copy.
		self assert: (x gcd: 0) identicalTo: x.
		self assert: (x gcd: y) identicalTo: y.
		self assert: (y gcd: x) identicalTo: x.
		self assert: (x * 3 gcd: x) identicalTo: x.
		self assert: (x * (2 raisedTo: bits * 2) + x gcd: x) identicalTo: x.
		self assert: (x negated * 7 gcd: x) identicalTo: x.
		self assert: (x gcd: x * 5) identicalTo: x.
		self assert: (x negated gcd: 0) equals: x.
		self deny: (x negated gcd: 0) == x.
		"equal magnitudes: the argument's, a new one for a negative argument, as its abs in Pharo's code"
		self assert: (x gcd: x negated) equals: x.
		self deny: (x gcd: x negated) == x.
		self assert: (x negated gcd: x) identicalTo: x.
		self assert: (x * 3 negated gcd: x) identicalTo: x.
		self deny: (x * 3 gcd: x negated) == x ].
	x := 2 raisedTo: 60.
	self assert: (x gcd: SmallInteger minVal) equals: x.
	self deny: (x gcd: SmallInteger minVal) == x.
	x := 3000 factorial.
	self assert: (6000 factorial gcd: x) identicalTo: x.
	self assert: 6000 factorial / x equals: ((3001 to: 6000) inject: 1 into: [ :p :k | p * k ])
]

{ #category : 'tests' }
VMPrimitiveOverridesGcdTest >> testSmallPaths [
	"Receivers of 7 to 9 bytes around 2^60, 2^62, 2^63 and 2^64, of both signs, with SmallIntegers of 1 to 60 bits (random, powers of two, their neighbours, multiples, SmallInteger minVal and maxVal, 0): Pharo's answers with gcdSmallBytes 8 (Cog's Euclid steps, then the primitive when two steps leave operands of 20 bits or more) and 0 (the primitive), whatever the VM"

	| random receivers arguments saved |
	VMPrimitiveOverrides hasGcd ifFalse: [ ^ self skip: 'the VM has no primDigitGcd in its LargeIntegers plugin' ].
	random := Random seed: 20261129.
	receivers := OrderedCollection new.
	#( 60 61 62 63 64 ) do: [ :bits |
		receivers
			add: (2 raisedTo: bits);
			add: (2 raisedTo: bits) - 1;
			add: (2 raisedTo: bits) + 1;
			add: (2 raisedTo: bits) - 3;
			add: (2 raisedTo: bits - 2) * 3;
			add: (self random: random bits: bits);
			add: (self random: random bits: bits) ].
	receivers := (receivers select: [ :each | each > SmallInteger maxVal ]) , (receivers collect: [ :each | each negated ]).
	receivers := receivers select: [ :each | each class ~~ SmallInteger ].
	arguments := OrderedCollection new.
	arguments addAll: #( 0 1 -1 2 3 -3 7 1000 16383 16384 -16384 1048575 1048576 1048577 ).
	arguments
		add: SmallInteger maxVal;
		add: SmallInteger minVal;
		add: SmallInteger minVal + 1.
	#( 8 14 20 21 24 31 40 50 59 ) do: [ :bits |
		arguments
			add: (2 raisedTo: bits);
			add: (2 raisedTo: bits) + 1;
			add: (2 raisedTo: bits) * 3 negated;
			add: (self random: random bits: bits);
			add: (self random: random bits: bits) negated ].
	saved := VMPrimitiveOverrides gcdSmallBytes.
	self assert: (VMPrimitiveOverrides classPool includesKey: #GcdSmallBytes).
	[
	#( 8 0 ) do: [ :smallBytes |
		receivers do: [ :x |
			arguments do: [ :y |
				self assertGcdOf: x and: y smallBytes: smallBytes.
				self assertGcdOf: x and: x * y smallBytes: smallBytes.
				"what Cog's steps run into: a multiple of y plus a small remainder"
				y = 0 ifFalse: [ self assertGcdOf: x // y * y + (y // 3) and: y smallBytes: smallBytes ] ] ].
		"the reviewers' shapes"
		{
			((2 raisedTo: 63) - 1) -> (2 raisedTo: 31).
			((2 raisedTo: 63) - 1) -> ((2 raisedTo: 31) + 1).
			((2 raisedTo: 63) - 3) -> (2 raisedTo: 31).
			((2 raisedTo: 61) + 1) -> (2 raisedTo: 59).
			((2 raisedTo: 61) * 3) -> ((2 raisedTo: 40) * 3).
			((2 raisedTo: 61) * 3) -> ((2 raisedTo: 14) * 3) } do: [ :pair |
			self assertGcdOf: pair key and: pair value smallBytes: smallBytes.
			self assertGcdOf: pair key negated and: pair value negated smallBytes: smallBytes ] ] ] ensure: [
		VMPrimitiveOverrides updateGcd ].
	self assert: VMPrimitiveOverrides gcdSmallBytes equals: saved
]

{ #category : 'tests' }
VMPrimitiveOverridesGcdTest >> testNotIntegers [
	"Fractions, Floats, nil and unnormalized LargeIntegers: the primitive fails, and Pharo's code answers or signals its error"

	| others large |
	VMPrimitiveOverrides hasGcd ifFalse: [ ^ self skip: 'the VM has no primDigitGcd in its LargeIntegers plugin' ].
	large := { 2 raisedTo: 100. (2 raisedTo: 70) * 3 negated. 100 factorial }.
	others := { 1 / 3. 2.5. 0.0. (2 raisedTo: 80) / 7. nil } , self unnormalized.
	large , #( 0 1 6 ) do: [ :x |
		others do: [ :y |
			self assertGcdOf: x and: y.
			self assertGcdOf: y and: x.
			self assert: (x primDigitGcd: y) isNil ] ].
	self unnormalized do: [ :x | self unnormalized do: [ :y | self assertGcdOf: x and: y ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesGcdTest >> testRandom [
	"Random integers of 30 to 50,000 bits, of both signs, with a common factor and without"

	| random |
	VMPrimitiveOverrides hasGcd ifFalse: [ ^ self skip: 'the VM has no primDigitGcd in its LargeIntegers plugin' ].
	random := Random seed: 20261128.
	#( 30 61 62 63 64 65 100 127 128 129 200 300 1000 3000 10000 ) do: [ :bits |
		#( 1 7 30 64 65 300 ) do: [ :factorBits |
			| g x y |
			g := self random: random bits: factorBits.
			x := self random: random bits: bits.
			y := self random: random bits: bits - (random nextInteger: 10) + 5.
			self assertGcdOf: x and: y.
			self assertGcdOf: x * g and: y * g negated.
			self assertGcdOf: (x * g) negated and: g.
			self assertGcdOf: x * g and: x * g.
			self assertGcdOf: (x bitShift: 70) * g and: (y bitShift: 64) * g ] ].
	2 timesRepeat: [
		| g |
		g := self random: random bits: 1000.
		self assertGcdOf: (self random: random bits: 50000) * g and: (self random: random bits: 49000) * g ].
	"exact multiples with large quotients: one division step, Burnikel & Ziegler's when both are long"
	#( 100 3000 10000 ) do: [ :bits |
		| g |
		g := self random: random bits: bits.
		#( 1 64 3000 20000 ) do: [ :qBits |
			| q |
			q := self random: random bits: qBits.
			self assertGcdOf: g * q and: g.
			self assertGcdOf: g and: g * q.
			self assertGcdOf: g * q + 1 and: g.
			self assertGcdOf: (g * q) negated and: g negated ] ].
	#( #( 3000 1500 ) #( 6000 3000 ) #( 1000 999 ) ) do: [ :pair |
		self assertGcdOf: pair first factorial and: pair last factorial ]
]

{ #category : 'tests' }
VMPrimitiveOverridesGcdTest >> testUsesThePlugin [
	"The primitive answers normalized Integers: a SmallInteger when the gcd fits, else a LargePositiveInteger"

	| big |
	VMPrimitiveOverrides hasGcd ifFalse: [ ^ self skip: 'the VM has no primDigitGcd in its LargeIntegers plugin' ].
	big := 2 raisedTo: 100.
	self assert: (big * 3 primDigitGcd: big * 5) equals: big.
	self assert: (big * 3 primDigitGcd: big * 5) class equals: LargePositiveInteger.
	self assert: (big * 3 primDigitGcd: big * 5 + 3) equals: 1.
	self assert: (big * 3 primDigitGcd: 6) equals: 6.
	self assert: (big * 3 primDigitGcd: 6) class equals: SmallInteger.
	self assert: ((big + 1) * 7 primDigitGcd: (big + 1) * 5) equals: big + 1.
	self assert: (big negated primDigitGcd: 0) equals: big.
	self assert: (SmallInteger minVal primDigitGcd: 0) equals: SmallInteger maxVal + 1.
	self assert: (SmallInteger minVal primDigitGcd: 0) class equals: LargePositiveInteger.
	self assert: (0 primDigitGcd: 0) equals: 0.
	self assert: ((2 raisedTo: 70) negated primDigitGcd: (2 raisedTo: 69) * 3) equals: (2 raisedTo: 69).
	self assert: (big primDigitGcd: 1 / 2) isNil.
	self assert: (big primDigitGcd: 2.0) isNil
]
