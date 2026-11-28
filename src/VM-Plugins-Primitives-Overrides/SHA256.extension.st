Extension { #name : 'SHA256' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SHA256 >> hashStream: aPositionableStream [
	"Hash the contents of the given stream from the current position to the end using SHA-256, the 256-bit variant of SHA-2. The SHA-2 family of algorithms are defined in FIPS PUB 180-4."
	"SHA256 new hashStream: (ReadStream on: 'foo')"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): when the receiver is exactly a SHA256 and aPositionableStream exactly a ReadStream on a ByteArray or a ByteString (as hashMessage: and HMAC make), the UtilsPlugin (version 1.4) hashes the whole blocks before the last one in one call, from the collection itself, and Pharo's processFinalBuffer:bitLength: pads the rest (hashReadStreamByPrimitive:). The digest, the stream's position and the registers are those of Pharo's code. Else, and when the primitive fails, Pharo's code below, unchanged, runs; its blocks go through the override of processBuffer:"

	| startPosition buf bitLength |
	(self hashReadStreamByPrimitive: aPositionableStream) ifNotNil: [ :digest | ^ digest ].
	self initializeTotals.

	aPositionableStream atEnd ifTrue: [ self processFinalBuffer: #() bitLength: 0 ].

	startPosition := aPositionableStream position.
	[ aPositionableStream atEnd ] whileFalse: [
		buf := aPositionableStream next: 64 into: (ByteArray new: 64).
		(aPositionableStream atEnd not and: [ buf size = 64 ])
			ifTrue: [ self processBuffer: buf ]
			ifFalse: [
				bitLength := (aPositionableStream position - startPosition) * 8.
				self processFinalBuffer: buf bitLength: bitLength ] ].

	^self finalHash asByteArrayOfSize: 32
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
SHA256 >> processBuffer: aByteArray [
	"Process given 64-byte buffer, accumulating the results in totalA through totalE."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): when the receiver is exactly a SHA256 and aByteArray a ByteArray of 64 bytes, the UtilsPlugin (version 1.4) hashes the block into the registers (processBlockByPrimitive:). Else, and when the primitive fails, Pharo's code below, unchanged, runs"

	| a b c d e f g h w |
	(self processBlockByPrimitive: aByteArray) ifTrue: [ ^ self ].
	totals := nil.

	"initialize registers a through e from the current totals"
	a := totalA copy.
	b := totalB copy.
	c := totalC copy.
	d := totalD copy.
	e := totalE copy.
	f := totalF copy.
	g := totalG copy.
	h := totalH copy.

	"expand and process the buffer"
	w := self expandedBlock: aByteArray.
	1 to: 64 do: [:i | | s0 maj t0 s1 ch t1 |
		s0 := (a copy leftRotateBy: -2).
		s0 bitXor: (a copy leftRotateBy: -13);
			bitXor: (a copy leftRotateBy: -22).
		maj := (a copy bitAnd: b).
		maj bitOr: (b copy bitAnd: c);
			bitOr: (c copy bitAnd: a).
		t0 := s0 copy += maj.
		s1 := (e copy leftRotateBy: -6).
		s1 bitXor: (e copy leftRotateBy: -11);
			bitXor: (e copy leftRotateBy: -25).
		ch := (e copy bitAnd: f).
		ch bitOr: ((e copy bitInvert) bitAnd: g).
		t1 := h copy += s1 += ch += (ThirtyTwoBitRegister new load: (self class roundConstants at: i)) += (w at: i) copy.
		h := g.
		g := f.
		f := e.
		e := d copy += t1.
		d := c.
		c := b.
		b := a.
		a := t0 += t1.
	"Transcript cr; show: i asString, String tab, a asString, String tab, b asString, String tab, c asString, String tab, d asString, String tab, e asString, String tab, f asString, String tab, g asString, String tab, h asString, String tab."
	].

	"add a through e into total accumulators"
	totalA += a.
	totalB += b.
	totalC += c.
	totalD += d.
	totalE += e.
	totalF += f.
	totalG += g.
	totalH += h
]
