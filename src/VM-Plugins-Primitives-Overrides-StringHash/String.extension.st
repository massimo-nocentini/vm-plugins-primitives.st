Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-StringHash' }
String class >> stringHash: aString initialHash: speciesHash [
	"Override of Pharo's method (Collections-Strings): the same answer, and no other messages than those of Pharo's code to aString (size, then basicAt: from 1 up, which the primitive does not send to the ByteStrings and ByteSymbols that it reads), to speciesHash (bitAnd:), to the size and to the hash, in less time. Pharo calls this method, not ByteString's, from MCMethodDefinition>>#hash, MCClassTraitDefinition>>#hash, Path>>#hash and Metacello's registrations, whatever the class of the string. After Pharo's first two statements, it tests stringSize only with ==, which sends nothing: 0 answers hash, and 1, 2 or 3 run Pharo's loop unrolled, the same messages without the loop's counting, so that they pay no test of the class (in the interpreter of the WebAssembly VM, reading a class costs more than these iterations). For more elements, MirrorPrimitives class>>#classOf: reads the class of aString and of hash without sending them a message, so that no object can answer another class. Exactly a ByteString or a ByteSymbol, with a SmallInteger hash and String as receiver, takes Pharo's ByteString class>>#stringHash:initialHash: (its primitive, primitiveStringHash of the MiscPrimitivePlugin, which String>>#hash already calls for ByteStrings and Symbols, or its own copy of the loop): the primitive keeps the hash in 32 bits, adds each byte and multiplies by 16r19660D, and answers the low 28 bits. Exactly a WideString or a WideSymbol with a SmallInteger hash, or a ByteString or a ByteSymbol sent to another receiver than String (so that ByteString class without its own method could not call this method again), runs a shorter loop on a 64-bit image: hash := hash + element * 16r19660D bitAnd: 16rFFFFFFF. Both are Pharo's arithmetic: 16r19660D = 16r65 * 16384 + 16r260D, so Pharo's hashMultiply is the product with 16r19660D modulo 2^28, for any integers, and the answer depends only on the low 28 bits of what it starts from. With a hash below 2^28 and elements below 2^32 the products stay below 2^54, SmallIntegers when 16r3FFFFFFF + 1 == 16r40000000. Every other object, and a hash that is not a SmallInteger, runs Pharo's loop below, unchanged. The method reads only Pharo's classes and sends only Pharo's methods, so that it works as soon as Monticello compiles it (Monticello hashes its definitions through it while it loads, before it initializes any class). VMPrimitiveOverrides hidden: does not switch it, since its answers and its messages are Pharo's"

	| stringSize hash low stringClass |
	stringSize := aString size.
	hash := speciesHash bitAnd: 16rFFFFFFF.
	stringSize == 0 ifTrue: [ ^ hash ].
	stringSize == 1 ifTrue: [
		hash := hash + (aString basicAt: 1).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
		^ hash ].
	stringSize == 2 ifTrue: [
		hash := hash + (aString basicAt: 1).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
		hash := hash + (aString basicAt: 2).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
		^ hash ].
	stringSize == 3 ifTrue: [
		hash := hash + (aString basicAt: 1).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
		hash := hash + (aString basicAt: 2).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
		hash := hash + (aString basicAt: 3).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
		^ hash ].
	stringClass := MirrorPrimitives classOf: aString.
	((stringClass == ByteString or: [ stringClass == ByteSymbol or: [ stringClass == WideString or: [ stringClass == WideSymbol ] ] ])
		and: [ (MirrorPrimitives classOf: hash) == SmallInteger ]) ifTrue: [
			(self == String and: [ stringClass == ByteString or: [ stringClass == ByteSymbol ] ]) ifTrue: [
				^ ByteString stringHash: aString initialHash: hash ].
			16r3FFFFFFF + 1 == 16r40000000 ifTrue: [
				1 to: stringSize do: [ :pos | hash := hash + (aString basicAt: pos) * 16r19660D bitAnd: 16rFFFFFFF ].
				^ hash ] ].
	1 to: stringSize do: [:pos |
		hash := hash + (aString basicAt: pos).
		"Begin hashMultiply"
		low := hash bitAnd: 16383.
		hash := (16r260D * low + ((16r260D * (hash // 16384) + (16r0065 * low) bitAnd: 16383) * 16384)) bitAnd: 16r0FFFFFFF.
	].
	^ hash
]
