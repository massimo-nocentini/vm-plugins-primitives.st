Extension { #name : 'SmallInteger' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SmallInteger >> printStringBase: b nDigits: n [
	"Return a string representation of this number in base b with n digits (left padded with 0).
	Should be invoked with: 0 <= self < (b raisedToInteger: n)."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): at:put: of the Character, where Pharo sends byteAt:put:, whose primitive fails with a Character on every digit before its fallback stores it"

	| integer next result |
	result := String new: n.
	integer := self.
	n to: 1 by: -1 do: [:i |
		next := integer // b.
		result at: i put: (Character digitValue: (integer - (next * b))).
		integer := next].
	^result
]
