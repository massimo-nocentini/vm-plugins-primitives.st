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
