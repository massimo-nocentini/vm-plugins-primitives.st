Extension { #name : 'WideString' }

{ #category : '*VM-Plugins-Primitives-Overrides-Strings' }
WideString class >> stringHash: aString initialHash: speciesHash [
	"Pharo's code of String class>>#stringHash:initialHash: (Collections-Strings), unchanged. String>>#hash of a WideString sends stringHash:initialHash: to its class; without this method it would reach the override of String class>>#stringHash:initialHash: (VM-Plugins-Primitives-Overrides-Strings) and pay its tests of the size and of the class (up to 4% on Dictionaries with keys of short WideStrings, 20% on the hash of a WideString of 1 character on Cog), for nothing: the primitive hashes only bytes. Removing this method leaves the same answers"

	| stringSize hash low |
	stringSize := aString size.
	hash := speciesHash bitAnd: 16rFFFFFFF.
	1 to: stringSize do: [:pos |
		hash := hash + (aString basicAt: pos).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
	].
	^ hash
]
