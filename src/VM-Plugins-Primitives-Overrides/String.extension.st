Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
String class >> stringHash: aString initialHash: speciesHash [
	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): for exactly a ByteString or a ByteSymbol and a SmallInteger speciesHash, primitiveStringHash of the MiscPrimitivePlugin, the primitive of ByteString class>>#stringHash:initialHash:, answers the hash (VMPrimitiveOverrides class>>#primStringHash:initialHash:). Pharo calls this method, not ByteString's, from MCMethodDefinition>>#hash, MCClassTraitDefinition>>#hash, Path>>#hash and Metacello's registrations, whatever the class of the string. The primitive computes the same function: it keeps the hash in 32 bits, adds each byte and multiplies by 16r19660D, and answers the low 28 bits; the loop below keeps the low 28 bits of the same sums and products (16r19660D = 16r65 * 16384 + 16r260D, and the hash is never negative, so // 16384 is the shift by 14 bits), from the low 28 bits of speciesHash, which are the same in both for a negative one. Else, when hidden, and when the primitive fails (a VM without the plugin), Pharo's code below, unchanged, runs: for WideStrings, WideSymbols, other classes, and a speciesHash that is not a SmallInteger"

	| stringSize hash low |
	((aString class == ByteString or: [ aString class == ByteSymbol ]) and: [ speciesHash class == SmallInteger and: [ VMPrimitiveOverrides hidden not ] ]) ifTrue: [
		(VMPrimitiveOverrides primStringHash: aString initialHash: speciesHash) ifNotNil: [ :answer | ^ answer ] ].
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
