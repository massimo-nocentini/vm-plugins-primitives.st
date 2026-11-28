Extension { #name : 'ThirtyTwoBitRegister' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ThirtyTwoBitRegister >> loadSum: anInteger [
	"Set my contents to anInteger, in 0..16rFFFFFFFF: hi first, then low, in the order in which #+= assigns them, so that a read-only register refuses the same field with the same value as in Pharo's SHA256>>#processBuffer:"

	hi := anInteger bitShift: -16.
	low := anInteger bitAnd: 16rFFFF
]
