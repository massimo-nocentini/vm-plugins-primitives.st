Extension { #name : 'SHA256' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SHA256 >> hashReadStreamByPrimitive: aStream [
	"The digest that Pharo's SHA256>>#hashStream: answers for aStream, when I am exactly a SHA256, aStream exactly a ReadStream on a ByteArray or a ByteString, not at its end, and the UtilsPlugin (version 1.4) hashes its blocks: the whole blocks before the last one in one call, from the collection, then the last 1 to 64 bytes as Pharo's loop hashes them, padded by processFinalBuffer:bitLength:. aStream is left at its end and my registers hold the final hash values, totals nil, as Pharo's code leaves them. nil, aStream unchanged, otherwise (Pharo's code must hash it then)"

	| bytes start stop blocks last final |
	(self class == SHA256 and: [ aStream class == ReadStream and: [ VMPrimitiveOverrides usesSHA256 ] ]) ifFalse: [ ^ nil ].
	bytes := aStream originalContents.
	(bytes class == ByteArray or: [ bytes class == ByteString ]) ifFalse: [ ^ nil ].
	start := aStream position + 1.
	stop := aStream readLimitForOverrides.
	(start <= stop and: [ stop <= bytes size ]) ifFalse: [ ^ nil ].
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
	"Whether the UtilsPlugin (version 1.4) has hashed aByteArray, a block of 64 bytes, into my registers, as Pharo's SHA256>>#processBuffer: does (totals nil): only when I am exactly a SHA256, aByteArray exactly a ByteArray of 64, and my registers ThirtyTwoBitRegisters; false, having changed nothing, otherwise"

	| registers state |
	(self class == SHA256 and: [ aByteArray class == ByteArray and: [ aByteArray size = 64 and: [ VMPrimitiveOverrides usesSHA256 ] ] ]) ifFalse: [ ^ false ].
	registers := {
		             totalA.
		             totalB.
		             totalC.
		             totalD.
		             totalE.
		             totalF.
		             totalG.
		             totalH }.
	(registers allSatisfy: [ :each | each class == ThirtyTwoBitRegister ]) ifFalse: [ ^ false ].
	state := WordArray new: 8.
	1 to: 8 do: [ :i | state at: i put: (registers at: i) asInteger ].
	(VMPrimitiveOverrides primSHA256: state bytes: aByteArray from: 1 to: 64) ifNil: [ ^ false ].
	totals := nil.
	1 to: 8 do: [ :i | (registers at: i) load: (state at: i) ].
	^ true
]
