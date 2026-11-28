Extension { #name : 'Number' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
Number >> printStringBase: base [
	"Return a String representation of this number in base b."
	"(10 printStringBase: 10) >>> '10'"
	"(-10 printStringBase: 10) >>> '-10'"
	"(10 printStringBase: 2) >>> '1010'"
	"(10 printStringBase: 16) >>> 'A'"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind printString of Floats: for a Float in base 10 with the exact policy, the UtilsPlugin answers the String (primPrintMode: 1); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		(base == 10 and: [ self isFloat and: [ FloatPrintPolicy value class == ExactFloatPrintPolicy ] ]) ifTrue: [
			(self primPrintMode: 1) ifNotNil: [ :string | ^ string ] ] ].
	^ String streamContents: [:strm | self printOn: strm base: base]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
Number class >> readFrom: stringOrStream [
	"Answer a number as described on aStream.  The number may
	be any accepted Smalltalk literal Number format.
	It can include a leading radix specification, as in 16rFADE.
	It can as well be NaN, Infinity or -Infinity for conveniency.
	If stringOrStream does not start with a valid number description, fail."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind String>>#asNumber and Float readFrom:: from a ByteString or a ReadStream on one, the UtilsPlugin reads the decimal Integers and Floats that NumberParser>>#nextNumber reads, as it reads them (VMPrimitiveOverrides class>>#readNumber:mode:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		(VMPrimitiveOverrides readNumber: stringOrStream mode: 0) ifNotNil: [ :number | ^ number ] ].
	^(NumberParser on: stringOrStream) nextNumber
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
Number class >> readFrom: stringOrStream ifFail: aBlock [
	"Answer a number as described on aStream.  The number may
	be any accepted Smalltalk literal Number format.
	It can include a leading radix specification, as in 16rFADE.
	It can as well be NaN, Infinity or -Infinity for conveniency.
	If input does not represent a valid number, then execute fail block
	and leave the stream positioned before offending character"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): from a ByteString or a ReadStream on one, the UtilsPlugin reads the decimal Integers and Floats that NumberParser>>#nextNumber reads, as it reads them (VMPrimitiveOverrides class>>#readNumber:mode:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		(VMPrimitiveOverrides readNumber: stringOrStream mode: 0) ifNotNil: [ :number | ^ number ] ].
	^(NumberParser on: stringOrStream) failBlock: aBlock; nextNumber
]
