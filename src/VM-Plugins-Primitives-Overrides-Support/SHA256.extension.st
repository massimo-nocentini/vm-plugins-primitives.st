Extension { #name : 'SHA256' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SHA256 >> hashReadStreamByPrimitive: aStream [
	"The digest that Pharo's SHA256>>#hashStream: answers for aStream, when I am exactly a SHA256, aStream exactly a ReadStream on a ByteArray or a ByteString, not read-only, not at its end, its position and readLimit SmallIntegers, and the UtilsPlugin (version 1.4) hashes its blocks: the whole blocks before the last one in one call, from the collection, then the last 1 to 64 bytes as Pharo's loop hashes them, padded by processFinalBuffer:bitLength:. aStream is left at its end and my registers hold the final hash values, totals nil, as Pharo's code leaves them. nil, aStream unchanged, otherwise (Pharo's code must hash it then)"

	| bytes start stop blocks last final |
	(self class == SHA256 and: [ aStream class == ReadStream and: [ VMPrimitiveOverrides usesSHA256 ] ]) ifFalse: [ ^ nil ].
	"Pharo's loop fails on a read-only stream when next:into: moves its position, the registers as initializeTotals made them"
	aStream isReadOnlyObject ifTrue: [ ^ nil ].
	bytes := aStream originalContents.
	(bytes class == ByteArray or: [ bytes class == ByteString ]) ifFalse: [ ^ nil ].
	"a position that is not a SmallInteger (nil, a Float) fails or is read by Pharo's code after initializeTotals: it is not added to here"
	start := aStream position.
	start class == SmallInteger ifFalse: [ ^ nil ].
	start := start + 1.
	stop := aStream readLimitForOverrides.
	"a Float or ScaledDecimal readLimit (ReadStream on:from:to: keeps it as it is) is read by Pharo's loop, whose min: 64 answers Integers, but is no size of a ByteArray"
	(stop class == SmallInteger and: [ start <= stop and: [ stop <= bytes size ] ]) ifFalse: [ ^ nil ].
	"Pharo's loop hashes a block of 64 bytes on its own only when bytes follow it: the last block, whole or not, is the final buffer"
	blocks := stop - start // 64.
	last := start + (64 * blocks).
	self initializeTotals.
	(VMPrimitiveOverrides primSHA256: totals bytes: bytes from: start to: last - 1) ifNil: [ ^ nil ].
	totalA load: (totals at: 1).
	totalB load: (totals at: 2).
	totalC load: (totals at: 3).
	totalD load: (totals at: 4).
	totalE load: (totals at: 5).
	totalF load: (totals at: 6).
	totalG load: (totals at: 7).
	totalH load: (totals at: 8).
	final := ByteArray new: stop - last + 1.
	final replaceFrom: 1 to: final size with: bytes startingAt: last.
	aStream setToEnd.
	self processFinalBuffer: final bitLength: stop - start + 1 * 8.
	^ self finalHash asByteArrayOfSize: 32
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SHA256 >> processBlockByPrimitive: aByteArray [
	"Whether the UtilsPlugin (version 1.4) has hashed aByteArray, a block of 64 bytes, into my registers, as Pharo's SHA256>>#processBuffer: does (totals nil): only when I am exactly a SHA256, aByteArray exactly a ByteArray of 64, and my registers 8 distinct ThirtyTwoBitRegisters whose halves are SmallIntegers in 0..16rFFFF (as Pharo's code makes them: a register shared by two of my variables takes both sums, and halves out of range are computed otherwise by Pharo's rounds); false, having changed nothing, otherwise. The tests are written out on my variables: a loop over an Array of them costs a third of the time of a block in the WebAssembly VM"

	| state |
	(self class == SHA256 and: [ aByteArray class == ByteArray and: [ aByteArray size = 64 and: [ VMPrimitiveOverrides usesSHA256 ] ] ]) ifFalse: [ ^ false ].
	state := WordArray new: 8.
	((self storeRegister: totalA into: state at: 1)
		and: [ (self storeRegister: totalB into: state at: 2)
		and: [ (self storeRegister: totalC into: state at: 3)
		and: [ (self storeRegister: totalD into: state at: 4)
		and: [ (self storeRegister: totalE into: state at: 5)
		and: [ (self storeRegister: totalF into: state at: 6)
		and: [ (self storeRegister: totalG into: state at: 7)
		and: [ self storeRegister: totalH into: state at: 8 ] ] ] ] ] ] ]) ifFalse: [ ^ false ].
	(totalA == totalB or: [ totalA == totalC or: [ totalA == totalD or: [ totalA == totalE or: [ totalA == totalF or: [ totalA == totalG or: [ totalA == totalH ] ] ] ] ] ]) ifTrue: [ ^ false ].
	(totalB == totalC or: [ totalB == totalD or: [ totalB == totalE or: [ totalB == totalF or: [ totalB == totalG or: [ totalB == totalH ] ] ] ] ]) ifTrue: [ ^ false ].
	(totalC == totalD or: [ totalC == totalE or: [ totalC == totalF or: [ totalC == totalG or: [ totalC == totalH ] ] ] ]) ifTrue: [ ^ false ].
	(totalD == totalE or: [ totalD == totalF or: [ totalD == totalG or: [ totalD == totalH ] ] ]) ifTrue: [ ^ false ].
	(totalE == totalF or: [ totalE == totalG or: [ totalE == totalH ] ]) ifTrue: [ ^ false ].
	(totalF == totalG or: [ totalF == totalH ]) ifTrue: [ ^ false ].
	totalG == totalH ifTrue: [ ^ false ].
	(VMPrimitiveOverrides primSHA256: state bytes: aByteArray from: 1 to: 64) ifNil: [ ^ false ].
	totals := nil.
	"hi first, then low, as Pharo's += writes them: a read-only register refuses the same field and value"
	totalA loadSum: (state at: 1).
	totalB loadSum: (state at: 2).
	totalC loadSum: (state at: 3).
	totalD loadSum: (state at: 4).
	totalE loadSum: (state at: 5).
	totalF loadSum: (state at: 6).
	totalG loadSum: (state at: 7).
	totalH loadSum: (state at: 8).
	^ true
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SHA256 >> storeRegister: aRegister into: aWordArray at: index [
	"Whether aRegister is a ThirtyTwoBitRegister whose halves are SmallIntegers in 0..16rFFFF, as Pharo's code makes them; then its value is stored at index of aWordArray"

	| hi low |
	aRegister class == ThirtyTwoBitRegister ifFalse: [ ^ false ].
	hi := aRegister hi.
	low := aRegister low.
	"both in 0..16rFFFF exactly when their bitOr: is"
	(hi class == SmallInteger and: [ low class == SmallInteger and: [ (hi bitOr: low) >= 0 and: [ (hi bitOr: low) <= 16rFFFF ] ] ]) ifFalse: [ ^ false ].
	aWordArray at: index put: (hi bitShift: 16) + low.
	^ true
]
