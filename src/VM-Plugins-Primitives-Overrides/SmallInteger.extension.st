Extension { #name : 'SmallInteger' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SmallInteger >> printOn: stream base: base length: minimumLength padded: padWithZeroes [
	"Return a String representation of this number in base b with a minimum length and padded by 0 if zeroFlag is set"

	"(String streamContents: [ :s | 10 printOn: s base: 10 length: 4 padded: true] ) >>> '0010'"
	"(String streamContents: [ :s | -10 printOn: s base: 10 length: 4 padded: true] ) >>> '-010'"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the UtilsPlugin writes the characters (primPrintBase:length:mode:), which are put on stream at once; else, and when the primitive fails, Pharo's code below, unchanged, runs"

	| n numberOfDigits totalLength divisor |
	VMPrimitiveOverrides hidden ifFalse: [
		(self
			 primPrintBase: base
			 length: minimumLength
			 mode: (padWithZeroes == true
					  ifTrue: [ 1 ]
					  ifFalse: [
						  padWithZeroes == false
							  ifTrue: [ 0 ]
							  ifFalse: [ nil ] ])) ifNotNil: [ :string |
			stream nextPutAll: string.
			^ self ] ].
	self < 0
		ifTrue: [
			n := self negated.
			totalLength := 1 ]
		ifFalse: [
			n := self.
			totalLength := 0 ].
	numberOfDigits := n numberOfDigitsInBase: base.
	totalLength := totalLength + numberOfDigits.
	padWithZeroes ifFalse: [
		[ totalLength < minimumLength ] whileTrue: [
			stream space.
			totalLength := totalLength + 1 ] ].
	n = self ifFalse: [ stream nextPut: $- ].
	padWithZeroes ifTrue: [
		[ totalLength < minimumLength ] whileTrue: [
			stream nextPut: $0.
			totalLength := totalLength + 1 ] ].
	divisor := (base raisedToInteger: numberOfDigits - 1).
	[ divisor > 0 ] whileTrue: [
		| digit |
		digit := n // divisor.
		stream nextPut: ('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ' at: digit + 1).
		n := n - (digit * divisor).
		divisor := divisor // base ]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
SmallInteger >> printStringBase: b [
	"Return a String representation of this number in base b.
	For SmallIntegers, it is more efficient to print directly in a String,
	rather than using a Stream like super."

	"(10 printStringBase: 10) >>> '10'"
	"(-10 printStringBase: 10) >>> '-10'"
	"(10 printStringBase: 2) >>> '1010'"
	"(10 printStringBase: 16) >>> 'A'"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind printString: the UtilsPlugin writes the String (primPrintBase:length:mode:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		(self primPrintBase: b length: 0 mode: 0) ifNotNil: [ :string | ^ string ] ].
	self < 0
		ifTrue: [^ '-'
				, (self negated printStringBase: b)].
	self < b
		ifTrue: [^ String
				with: (Character digitValue: self)].
	^ self printStringBase: b nDigits: (self numberOfDigitsInBase: b)
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
SmallInteger >> printStringBase: b nDigits: n [
	"Return a string representation of this number in base b with n digits (left padded with 0).
	Should be invoked with: 0 <= self < (b raisedToInteger: n)."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the UtilsPlugin writes the String when 0 <= self < (b raisedToInteger: n) (primPrintBase:length:mode:); else, and when the primitive fails, Pharo's code below, with at:put: of the Character where Pharo sends byteAt:put:, whose primitive fails with a Character on every digit before its fallback stores it"

	| integer next result |
	VMPrimitiveOverrides hidden ifFalse: [
		(self primPrintBase: b length: n mode: 2) ifNotNil: [ :string | ^ string ] ].
	result := String new: n.
	integer := self.
	n to: 1 by: -1 do: [:i |
		next := integer // b.
		result at: i put: (Character digitValue: (integer - (next * b))).
		integer := next].
	^result
]
