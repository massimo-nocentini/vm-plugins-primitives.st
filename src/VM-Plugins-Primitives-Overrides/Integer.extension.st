Extension { #name : 'Integer' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
Integer class >> readFrom: aStringOrStream base: base [
	"Answer an instance of one of the concrete subclasses if Integer.
	Initial minus sign accepted, and bases > 10 use letters A-Z.
	Imbedded radix specifiers not allowed;  use Number
	class readFrom: for that.
	Raise an Error if there are no digits.
	If stringOrStream dos not start with a valid number description, answer 0 for backward compatibility. This is not clever and should better be changed."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind Integer readFrom:: in base 10, from a ByteString or a ReadStream on one, the UtilsPlugin reads the digits of a SmallInteger as NumberParser>>#nextIntegerBase: reads them (VMPrimitiveOverrides class>>#readNumber:mode:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		base == 10 ifTrue: [
			(VMPrimitiveOverrides readNumber: aStringOrStream mode: 1) ifNotNil: [ :number | ^ number ] ] ].
	^(NumberParser on: aStringOrStream) nextIntegerBase: base
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
Integer class >> readFrom: aStringOrStream ifFail: aBlock [
	"Answer an instance of one of the concrete subclasses if Integer.
	Initial minus sign accepted.
	Imbedded radix specifiers not allowed;  use Number
	class readFrom: for that.
	Execute aBlock if there are no digits."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): from a ByteString or a ReadStream on one, the UtilsPlugin reads the digits of a SmallInteger as NumberParser>>#nextIntegerBase:ifFail: reads them (VMPrimitiveOverrides class>>#readNumber:mode:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		(VMPrimitiveOverrides readNumber: aStringOrStream mode: 1) ifNotNil: [ :number | ^ number ] ].
	^(NumberParser on: aStringOrStream) nextIntegerBase: 10 ifFail: aBlock
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
Integer >> gcd: anInteger [
	"See Knuth, Vol 2, 4.5.2, Algorithm L"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind the gcd: of LargeIntegers (the arithmetic of Fractions, lcm:): for an Integer argument the LargeIntegers plugin computes the gcd (primDigitGcd:, the same algorithm in C), which is the answer of the code below, the same object when that is the operand of the smaller magnitude (gcd: 0, of a multiple, of an equal Integer: the argument); else, and when the primitive fails, Pharo's code below, unchanged, runs, and so it does for every gcd: when VMPrimitiveOverrides gcdSmallBytes is nil (hidden, no primitive). On Cog (gcdSmallBytes 8) a receiver of 8 bytes below 2^63 in magnitude with a nonzero SmallInteger argument takes Euclid's steps of the last line of Pharo's code (SmallInteger>>#gcd:) after one remainder of the receiver, which the JIT computes on 64-bit integers, faster than a call of the primitive and than the steps of Pharo's code before them; the primitive only when the two first steps leave both operands of 20 bits or more, whose Euclid is longer than the call"

	"Initialize"
	| higher u v k uHat vHat a b c d vPrime vPrimePrime q t |
	VMPrimitiveOverrides gcdSmallBytes ifNotNil: [ :smallBytes |
		(smallBytes > 0 and: [ anInteger class == SmallInteger and: [ anInteger ~= 0 and: [ self bytesCount = smallBytes and: [ (self byteAt: smallBytes) < 128 ] ] ] ])
			ifTrue: [
				v := self \\ (u := anInteger).
				v = 0 ifFalse: [ v := u \\ (u := v) ].
				(v >= 1048576 or: [ v <= -1048576 ]) ifTrue: [ (u primDigitGcd: v) ifNotNil: [ :gcd | ^ gcd ] ].
				[ v = 0 ] whileFalse: [ v := u \\ (u := v) ].
				^ u abs ]
			ifFalse: [ (self primDigitGcd: anInteger) ifNotNil: [ :gcd | ^ gcd ] ] ].
	higher := SmallInteger maxVal highBit.
	u := self abs max: (v := anInteger abs).
	v := self abs min: v.
	[v class == SmallInteger]
		whileFalse:
			[(uHat := u bitShift: (k := higher - u highBit)) class == SmallInteger
				ifFalse:
					[k := k - 1.
					uHat := uHat bitShift: -1].
			vHat := v bitShift: k.
			a := 1.
			b := 0.
			c := 0.
			d := 1.
			"Test quotient"
			[(vPrime := vHat + d) ~= 0
				and: [(vPrimePrime := vHat + c) ~= 0 and: [(q := uHat + a // vPrimePrime) = (uHat + b // vPrime)]]]
				whileTrue:
					["Emulate Euclid"
					c := a - (q * (a := c)).
					d := b - (q * (b := d)).
					vHat := uHat - (q * (uHat := vHat))].
			"Multiprecision step"
			b = 0
				ifTrue:
					[v := u rem: (u := v)]
				ifFalse:
					[t := u * a + (v * b).
					v := u * c + (v * d).
					u := t]].
	^ v gcd: u
]
