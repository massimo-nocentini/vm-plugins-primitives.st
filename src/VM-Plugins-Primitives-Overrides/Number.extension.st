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
