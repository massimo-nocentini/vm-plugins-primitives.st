Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Strings' }
String class >> stringHash: aString initialHash: speciesHash [
	"Override of Pharo's method (Collections-Strings): after Pharo's first two statements, for exactly a ByteString or a ByteSymbol of at least 2 bytes, Pharo's ByteString class>>#stringHash:initialHash: answers, from hash, the low 28 bits of speciesHash: its primitive, primitiveStringHash of the MiscPrimitivePlugin, which String>>#hash already calls for every ByteString and Symbol, or, without it, its own copy of the loop below. Pharo calls this method, not ByteString's, from MCMethodDefinition>>#hash, MCClassTraitDefinition>>#hash, Path>>#hash and Metacello's registrations, whatever the class of the string. The answer is the same: the primitive keeps the hash in 32 bits, adds each byte and multiplies by 16r19660D, and answers the low 28 bits; the loop below keeps the low 28 bits of the same sums and products (16r19660D = 16r65 * 16384 + 16r260D, and the hash is never negative, so // 16384 is the shift by 14 bits), so both depend only on the low 28 bits of what they start from, and both start from hash. Pharo's code below, unchanged, runs for 0 or 1 byte (the JIT of Cog runs the loop on 1 byte faster than it calls the primitive), for WideStrings and other classes, and when hash is not a SmallInteger, which only an initial hash that is not an integer can give. The test reads only aString's class and stringSize, and only with 2 <= stringSize, the comparison that the loop makes next with 1, so that an object whose size is not an integer raises what Pharo's code raises. It reads no variable and sends no method of this repository, so that it works as soon as it is compiled: Monticello hashes its definitions through it while it loads, before it initializes any class. VMPrimitiveOverrides hidden: does not switch it, since both of its ways are Pharo's code. WideString class and WideSymbol class have their own copy of Pharo's code, so that String>>#hash of their instances does not go through the test"

	| stringSize hash low |
	stringSize := aString size.
	hash := speciesHash bitAnd: 16rFFFFFFF.
	(2 <= stringSize and: [ (aString class == ByteString or: [ aString class == ByteSymbol ]) and: [ hash class == SmallInteger ] ]) ifTrue: [
		^ ByteString stringHash: aString initialHash: hash ].
	1 to: stringSize do: [:pos |
		hash := hash + (aString basicAt: pos).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
	].
	^ hash
]
