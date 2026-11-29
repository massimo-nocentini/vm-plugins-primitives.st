Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Strings' }
String class >> stringHash: aString initialHash: speciesHash [
	"Override of Pharo's method (Collections-Strings): after Pharo's first statement, whose stringSize it reads, for exactly a ByteString or a ByteSymbol of at least VMPrimitiveStringHashMinimum bytes and a SmallInteger speciesHash, primitiveStringHash of the MiscPrimitivePlugin, the primitive of ByteString class>>#stringHash:initialHash:, answers the hash (VMPrimitiveStringOverrides class>>#primStringHash:initialHash:). Pharo calls this method, not ByteString's, from MCMethodDefinition>>#hash, MCClassTraitDefinition>>#hash, Path>>#hash and Metacello's registrations, whatever the class of the string. The primitive computes the same function: it keeps the hash in 32 bits, adds each byte and multiplies by 16r19660D, and answers the low 28 bits; the loop below keeps the low 28 bits of the same sums and products (16r19660D = 16r65 * 16384 + 16r260D, and the hash is never negative, so // 16384 is the shift by 14 bits), from the low 28 bits of speciesHash, which are the same in both for a negative one. Else Pharo's code below, unchanged, runs: for shorter strings (the global variable VMPrimitiveStringHashMinimum, set by VMPrimitiveStringOverrides: 3 on Cog, 1 elsewhere, SmallInteger maxVal when hidden or on a VM without the plugin), for WideStrings, other classes and a speciesHash that is not a SmallInteger, and when the primitive fails. WideString class and WideSymbol class have their own copy of Pharo's code, so that String>>#hash of their instances does not pay these tests"

	| stringSize hash low |
	stringSize := aString size.
	(stringSize >= VMPrimitiveStringHashMinimum and: [ (aString class == ByteString or: [ aString class == ByteSymbol ]) and: [ speciesHash class == SmallInteger ] ]) ifTrue: [
		hash := VMPrimitiveStringOverrides primStringHash: aString initialHash: speciesHash.
		hash ifNotNil: [ ^ hash ] ].
	hash := speciesHash bitAnd: 16rFFFFFFF.
	1 to: stringSize do: [:pos |
		hash := hash + (aString basicAt: pos).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
	].
	^ hash
]
