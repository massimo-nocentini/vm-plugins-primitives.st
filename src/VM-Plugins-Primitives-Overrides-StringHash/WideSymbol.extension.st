Extension { #name : 'WideSymbol' }

{ #category : '*VM-Plugins-Primitives-Overrides-StringHash' }
WideSymbol class >> stringHash: aString initialHash: speciesHash [
	"Pharo's code of String class>>#stringHash:initialHash: (Collections-Strings), unchanged. String>>#hash of a WideSymbol sends stringHash:initialHash: to its class; this method keeps that hash Pharo's code, as in an image without the package, instead of the override of String class>>#stringHash:initialHash: (VM-Plugins-Primitives-Overrides-StringHash), which is for the senders of stringHash:initialHash: to String. Removing this method leaves the same answers"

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
