Extension { #name : 'NumberParser' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
NumberParser >> nextIntegerBase: aRadix [
	"Form an integer with following digits.
	Fail if no digit found"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind Integer readFrom:: in base 10, when the source is a ReadStream on a ByteString, the UtilsPlugin reads the digits of a SmallInteger as the code below does (primNextNumberMode:maxExponent:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	| isNeg value |
	VMPrimitiveOverrides hidden ifFalse: [
		(aRadix == 10 and: [ self class == NumberParser and: [ sourceStream class == ReadStream ] ]) ifTrue: [
			(sourceStream primNextNumberMode: 1 maxExponent: 0) ifNotNil: [ :number | ^ number ] ] ].
	isNeg := self peekSignIsMinus.
	value := self nextUnsignedIntegerBase: aRadix.
	^isNeg
		ifTrue: [value negated]
		ifFalse: [value]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
NumberParser >> nextIntegerBase: aRadix ifFail: aBlock [
	"Form an integer with optional sign and following digits from sourceStream."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind Integer readFrom:ifFail:: in base 10, when the source is a ReadStream on a ByteString, the UtilsPlugin reads the digits of a SmallInteger as the code below does (primNextNumberMode:maxExponent:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	| isNeg value |
	VMPrimitiveOverrides hidden ifFalse: [
		(aRadix == 10 and: [ self class == NumberParser and: [ sourceStream class == ReadStream ] ]) ifTrue: [
			(sourceStream primNextNumberMode: 1 maxExponent: 0) ifNotNil: [ :number | ^ number ] ] ].
	isNeg := self peekSignIsMinus.
	value := self nextUnsignedIntegerOrNilBase: aRadix.
	value ifNil: [^aBlock value].
	^isNeg
		ifTrue: [value negated]
		ifFalse: [value]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
NumberParser >> nextNumber [
	"Main method for reading a number.
	 This one can read Float Integer and ScaledDecimal"
	
	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind Number readFrom:, String>>asNumber and the literals of the compiler: when the source is a ReadStream on a ByteString, the UtilsPlugin reads the decimal Integers and Floats that it reads exactly as the code below does, and leaves the stream where this code would (primNextNumberMode:maxExponent:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	| numberOfTrailingZeroInIntegerPart |
	VMPrimitiveOverrides hidden ifFalse: [
		(self class == NumberParser and: [ sourceStream class == ReadStream ]) ifTrue: [
			(sourceStream primNextNumberMode: 0 maxExponent: self maxExponent) ifNotNil: [ :number | ^ number ] ] ].
	base := 10.
	neg := self peekSignIsMinus.
	integerPart := self nextUnsignedIntegerOrNilBase: base.
	integerPart ifNil: [
		"This is not a regular number beginning with a digit
		It is time to check for exceptional condition NaN and Infinity"
		^self readNamedFloatOrFail].
	numberOfTrailingZeroInIntegerPart := nDigits - lastNonZero.
	(sourceStream peekFor: $r)
		ifTrue: ["<base>r<integer>"
			(base := integerPart) < 2
				ifTrue: [
					sourceStream skip: -1. "Note, the faulty $r is not consumed and is not part or the invalid number."
					^ self expected: 'an integer greater than 1 as valid radix'].
			self peekSignIsMinus
				ifTrue: [neg := neg not].
			integerPart := self nextUnsignedIntegerBase: base.
			numberOfTrailingZeroInIntegerPart := nDigits - lastNonZero].
	^ (sourceStream peekFor: $.)
		ifTrue: [self readNumberWithFractionPartNumberOfTrailingZeroInIntegerPart: numberOfTrailingZeroInIntegerPart]
		ifFalse: [self makeIntegerOrScaledIntegerOrFloat]
]
