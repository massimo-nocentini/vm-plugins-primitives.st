"
I check the overrides of `SHA256>>#hashStream:` and `#processBuffer:`: their digests, the positions they leave the streams at and the state they leave in the SHA256 (its registers and `totals`) are those of Pharo's code, which the same overrides run with `VMPrimitiveOverrides hidden: true`, on random messages of 0 to 1,100 bytes hashed in 9 ways (messages, ReadStreams on ByteArrays and ByteStrings, ranges and advanced positions of them, read-only collections, and streams that Pharo's loop reads block by block), on streams whose bounds are Floats or ScaledDecimals, positions that are not numbers, read-only streams, registers and SHA256s (compared by the class and the text of the errors) and SHA256s whose registers Pharo's code does not make, and on NIST's vectors of SHA-256, RFC 4231's of HMAC-SHA256 and messages of megabytes, whose digests were computed by Python's hashlib. Without a UtilsPlugin of version 1.4 the comparisons skip; the vectors then check Pharo's code.
"
Class {
	#name : 'VMPrimitiveOverridesSHA256Test',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesSHA256Test >> bytes: n [
	"n random bytes"

	^ (ByteArray new: n) collect: [ :each | (random next * 256) floor ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSHA256Test >> hex: aString repeated: n [
	"A ByteArray of n times the bytes of aString, a hexadecimal text"

	| unit |
	unit := ByteArray readHexFrom: aString.
	^ ByteArray new: unit size * n streamContents: [ :stream | n timesRepeat: [ stream nextPutAll: unit ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSHA256Test >> outcomeOf: aBlock [
	"What aBlock, which makes a SHA256 and a stream and hashes one with the other, answers: { the digest, or the class and the text of the error. the position of the stream and whether it is at its end (or the class of the error atEnd raises). the registers of the SHA256 as Integers. its totals }"

	| sha stream answer |
	sha := SHA256 new.
	answer := [ aBlock value: sha value: [ :s | stream := s ] ]
		          on: Error
		          do: [ :error | { error class. error messageText asString } ].
	^ {
		  answer.
		  (stream ifNotNil: [ { stream position. [ stream atEnd ] on: Error do: [ :error | error class ] } ]).
		  (#( totalA totalB totalC totalD totalE totalF totalG totalH ) collect: [ :name |
			   (sha instVarNamed: name) ifNotNil: [ :register | register asInteger ] ]).
		  (sha instVarNamed: #totals) }
]

{ #category : 'helpers' }
VMPrimitiveOverridesSHA256Test >> pharo: aBlock [
	"The value of aBlock with Pharo's code"

	| hidden |
	hidden := VMPrimitiveOverrides hidden.
	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: hidden ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSHA256Test >> readOnly: anObject [

	anObject beReadOnlyObject.
	^ anObject
]

{ #category : 'running' }
VMPrimitiveOverridesSHA256Test >> setUp [

	super setUp.
	random := Random seed: 256
]

{ #category : 'helpers' }
VMPrimitiveOverridesSHA256Test >> skipWithoutPlugin [

	VMPrimitiveOverrides hasSHA256 ifFalse: [ self skip: 'the VM has no UtilsPlugin of version 1.4 or later' ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSHA256Test >> testErrorsAreThoseOfPharo [
	"The inputs that Pharo's code refuses, or reads otherwise, are refused or read so with the overrides"

	self skipWithoutPlugin.
	{
		[ :sha :keep | sha processBuffer: (ByteArray new: 63) ].
		[ :sha :keep | sha initializeTotals; processBuffer: (ByteArray new: 63) ].
		[ :sha :keep | sha processBuffer: (ByteArray new: 64) ].
		[ :sha :keep | sha initializeTotals; processBuffer: (ByteArray new: 65 withAll: 7); finalHash ].
		[ :sha :keep | sha initializeTotals; processBuffer: (String new: 64 withAll: $a); finalHash ].
		[ :sha :keep | sha initializeTotals; processBuffer: ((1 to: 64) asArray); finalHash ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (ByteArray new: 10) from: 3 to: 20)) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (ByteArray new: 100) from: 50 to: 40)) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: ((1 to: 200) collect: [ :i | i ]))) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: ((1 to: 200) collect: [ :i | i * 2 ]))) ].
		[ :sha :keep | sha hashStream: (keep value: 'a€b' readStream) ].
		[ :sha :keep | sha hashStream: (keep value: (String new: 150 withAll: $é) asWideString readStream) ].
		[ :sha :keep | sha hashStream: (keep value: #abcdefg readStream) ].
		"on:from:to: keeps a readLimit that is a Float or a ScaledDecimal, which Pharo's loop reads (min: 64 answers Integers)"
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (1 to: 200) asByteArray from: 1 to: 128.0)) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (1 to: 200) asByteArray from: 1 to: 192.0)) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (1 to: 200) asByteArray from: 1 to: 64.0)) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (1 to: 200) asByteArray from: 1 to: 70.0)) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (1 to: 200) asByteArray from: 1 to: 199.5)) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (1 to: 200) asByteArray from: 1 to: 128s2)) ].
		[ :sha :keep | sha hashStream: (keep value: (ReadStream on: (String new: 200 withAll: $q) from: 1 to: 128.0)) ].
		[ :sha :keep | sha hashStream: (keep value: ((ReadStream on: (1 to: 200) asByteArray) position: 64.0; yourself)) ].
		[ :sha :keep | sha hashStream: (keep value: ((ReadStream on: (1 to: 200) asByteArray) position: 3.0; yourself)) ].
		"positions that are not numbers: Pharo's code fails after initializeTotals, in atEnd or next:into:"
		[ :sha :keep | sha hashStream: (keep value: ((ReadStream on: (1 to: 200) asByteArray) instVarNamed: #position put: nil; yourself)) ].
		[ :sha :keep | sha hashStream: (keep value: ((ReadStream on: (1 to: 200) asByteArray) instVarNamed: #position put: '3'; yourself)) ].
		[ :sha :keep | sha hashStream: (keep value: ((ReadStream on: (1 to: 200) asByteArray) instVarNamed: #position put: #'3'; yourself)) ].
		[ :sha :keep | sha hashStream: (keep value: ((ReadStream on: (1 to: 200) asByteArray) instVarNamed: #position put: $a; yourself)) ].
		"a read-only stream: Pharo's loop fails when it moves the position, the registers as initializeTotals made them"
		[ :sha :keep | sha hashStream: (keep value: (self readOnly: (ReadStream on: (1 to: 200) asByteArray))) ].
		[ :sha :keep | sha hashStream: (keep value: (self readOnly: (ReadStream on: (String new: 100 withAll: $q)))) ].
		[ :sha :keep | sha hashMessage: (self readOnly: (1 to: 200) asByteArray) ].
		"a read-only register: Pharo's += writes hi first, the error names that field and value"
		[ :sha :keep | sha initializeTotals. (sha instVarNamed: #totalA) beReadOnlyObject. sha processBuffer: (ByteArray new: 64 withAll: 5) ].
		[ :sha :keep | sha initializeTotals. (sha instVarNamed: #totalC) beReadOnlyObject. sha processBuffer: (ByteArray new: 64 withAll: 5) ].
		[ :sha :keep | sha initializeTotals. (sha instVarNamed: #totalH) beReadOnlyObject. sha processBuffer: (ByteArray new: 64 withAll: 5) ].
		[ :sha :keep | sha initializeTotals. (sha instVarNamed: #totalE) beReadOnlyObject. [ sha processBuffer: (ByteArray new: 64 withAll: 5) ] on: ModificationForbidden do: [ :e | e object beWritableObject. e retryModification ]. sha finalHash ].
		"a read-only SHA256"
		[ :sha :keep | sha initializeTotals; beReadOnlyObject. sha processBuffer: (ByteArray new: 64 withAll: 5) ].
		[ :sha :keep | sha beReadOnlyObject. sha hashStream: (keep value: (ReadStream on: (1 to: 200) asByteArray)) ].
		[ :sha :keep | sha hashMessage: nil ].
		[ :sha :keep | sha hashMessage: 'déjà' ].
		[ :sha :keep | sha hashMessage: 'déjà €' ] } do: [ :each |
		self assert: (self outcomeOf: each) equals: (self pharo: [ self outcomeOf: each ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSHA256Test >> testForeignRegisters [
	"Registers that Pharo's code does not make (halves out of 0..16rFFFF, one register in two variables) are left to Pharo's code, which computes them otherwise than SHA-256"

	| block names pairs cases |
	self skipWithoutPlugin.
	block := self bytes: 64.
	names := #( totalA totalB totalC totalD totalE totalF totalG totalH ).
	cases := OrderedCollection withAll: {
		[ :sha | (sha instVarNamed: #totalD) byte1: 300 byte2: 300 byte3: 1 byte4: 1 ].
		[ :sha | (sha instVarNamed: #totalA) byte1: 0 byte2: 0 byte3: 300 byte4: 1 ].
		[ :sha | (sha instVarNamed: #totalH) byte1: 255 byte2: 255 byte3: 255 byte4: 256 ].
		[ :sha | (sha instVarNamed: #totalC) byte1: 0 byte2: 0 byte3: -1 byte4: 0 ].
		[ :sha | (sha instVarNamed: #totalE) byte1: -1 byte2: 0 byte3: 0 byte4: 0 ].
		"a copy is another register: the primitive hashes it"
		[ :sha | sha instVarNamed: #totalB put: (sha instVarNamed: #totalA) copy ].
		[ :sha | (sha instVarNamed: #totalB) byte1: 255 byte2: 255 byte3: 255 byte4: 255 ] }.
	"every pair of variables sharing one register (the pairs first: a block in an inlined loop would see its last indices)"
	pairs := OrderedCollection new.
	1 to: 8 do: [ :i | i + 1 to: 8 do: [ :j | pairs add: { names at: i. names at: j } ] ].
	cases addAll: (pairs collect: [ :pair | [ :sha | sha instVarNamed: pair second put: (sha instVarNamed: pair first) ] ]).
	self assert: cases size equals: 35.
	cases do: [ :each |
		| outcome |
		outcome := [ :sha :keep |
		           sha initializeTotals.
		           each value: sha.
		           sha processBuffer: block copy.
		           sha processBuffer: block reversed.
		           sha finalHash ].
		self assert: (self outcomeOf: outcome) equals: (self pharo: [ self outcomeOf: outcome ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSHA256Test >> testHMAC [
	"RFC 4231's vectors of HMAC-SHA256 (test cases 1 to 4, 6 and 7), and HMACs of random keys and messages, the same as with Pharo's code"

	| keys |
	#( #( '0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b' 1 '4869205468657265' 1 'b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7' )
	   #( '4a656665' 1 '7768617420646f2079612077616e7420666f72206e6f7468696e673f' 1 '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843' )
	   #( 'aa' 20 'dd' 50 '773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe' )
	   #( '0102030405060708090a0b0c0d0e0f10111213141516171819' 1 'cd' 50 '82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b' )
	   #( 'aa' 131 '54657374205573696e67204c6172676572205468616e20426c6f636b2d53697a65204b6579202d2048617368204b6579204669727374' 1 '60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54' ) ) do: [ :each |
		| key message |
		key := self hex: each first repeated: each second.
		message := self hex: each third repeated: each fourth.
		self assert: (SHA256 new hmac key: key; digestMessage: message) hex equals: each fifth.
		self assert: (self pharo: [ (SHA256 new hmac key: key; digestMessage: message) hex ]) equals: each fifth ].
	self
		assert: (SHA256 new hmac
				 key: (ByteArray new: 131 withAll: 16rAA);
				 digestMessage: 'This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.' asByteArray) hex
		equals: '9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2'.
	self skipWithoutPlugin.
	keys := #( 0 1 32 63 64 65 100 200 ) collect: [ :n | self bytes: n ].
	keys do: [ :key |
		#( 0 1 55 56 64 119 120 300 ) do: [ :n |
			| message hmac fast |
			message := self bytes: n.
			"one HMAC for every message, as its users keep one"
			hmac := SHA256 new hmac key: key; yourself.
			fast := hmac digestMessage: message.
			self assert: fast equals: (self pharo: [ SHA256 new hmac key: key; digestMessage: message ]).
			self assert: (hmac digestMessage: message) equals: fast ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSHA256Test >> testMegabytes [
	"Messages of megabytes, whose digests Python's hashlib computed, hashed whole and through the loop of Pharo's hashStream: (a ZnBufferedReadStream: block by block, by the override of processBuffer:)"

	| pattern |
	self timeLimit: 60 seconds.
	self skipWithoutPlugin.
	pattern := ByteArray new: 3 * 1024 * 1024.
	1 to: pattern size do: [ :i | pattern at: i put: i * i + 17 \\ 256 ].
	self assert: (SHA256 hashMessage: pattern) hex equals: 'cf7abfb979454424917832e511b927c717dbd1742327ccb8a194780d73705d2e'.
	self
		assert: (SHA256 new hashStream: (ZnBufferedReadStream on: pattern readStream)) hex
		equals: 'cf7abfb979454424917832e511b927c717dbd1742327ccb8a194780d73705d2e'.
	self assert: (SHA256 hashMessage: (String new: 1000000 withAll: $a)) hex equals: 'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0'.
	self assert: (SHA256 hashMessage: (ByteArray new: 1000000)) hex equals: 'd29751f2649b32ff572b5e0a9f541ea660a50f94ff0beedfb0b692b924cc8025'.
	self
		assert: (SHA256 new hashStream: (ReadStream on: pattern from: 1000001 to: 2000000)) hex
		equals: (SHA256 hashMessage: (pattern copyFrom: 1000001 to: 2000000)) hex
]

{ #category : 'tests' }
VMPrimitiveOverridesSHA256Test >> testNISTVectors [
	"FIPS 180-4's examples and NIST's additional vectors of SHA-256 (but the one of 512 MiB), with the overrides and with Pharo's code (but those of a million bytes, which Pharo's code takes seconds to hash in the WebAssembly VM; Pharo's SHA256Test hashes one)"

	#( #( '' 1 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855' )
	   #( '616263' 1 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad' )
	   #( '6162636462636465636465666465666765666768666768696768696a68696a6b696a6b6c6a6b6c6d6b6c6d6e6c6d6e6f6d6e6f706e6f7071' 1 '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1' )
	   #( '61626364656667686263646566676869636465666768696a6465666768696a6b65666768696a6b6c666768696a6b6c6d6768696a6b6c6d6e68696a6b6c6d6e6f696a6b6c6d6e6f706a6b6c6d6e6f70716b6c6d6e6f7071726c6d6e6f707172736d6e6f70717273746e6f707172737475' 1 'cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1' )
	   #( 'bd' 1 '68325720aabd7c82f30f554b313d0570c95accbb7dc4b5aae11204c08ffe732b' )
	   #( 'c98c8e55' 1 '7abc22c0ae5af26ce93dbb94433a0e0b2e119d014f8e7f65bd56c61ccccd9504' )
	   #( '00' 55 '02779466cdec163811d078815c633f21901413081449002f24aa3e80f0b88ef7' )
	   #( '00' 56 'd4817aa5497628e7c77e6b606107042bbba3130888c5f47a375e6179be789fbb' )
	   #( '00' 57 '65a16cb7861335d5ace3c60718b5052e44660726da4cd13bb745381b235a1785' )
	   #( '00' 64 'f5a5fd42d16a20302798ef6ed309979b43003d2320d9f0e8ea9831a92759fb4b' )
	   #( '00' 1000 '541b3e9daa09b20bf85fa273e5cbd3e80185aa4ec298e765db87742b70138a53' )
	   #( '41' 1000 'c2e686823489ced2017f6059b8b239318b6364f6dcd835d0a519105a1eadd6e4' )
	   #( '55' 1005 'f4d62ddec0f3dd90ea1380fa16a5ff8dc4c54b21740650f24afc4120903552b0' )
	   #( '61' 1000000 'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0' )
	   #( '00' 1000000 'd29751f2649b32ff572b5e0a9f541ea660a50f94ff0beedfb0b692b924cc8025' ) ) do: [ :each |
		| message |
		message := self hex: each first repeated: each second.
		self assert: (SHA256 hashMessage: message) hex equals: each third.
		self assert: (SHA256 new hashStream: message asString readStream) hex equals: each third.
		message size < 100000 ifTrue: [
			self assert: (self pharo: [ (SHA256 hashMessage: message) hex ]) equals: each third ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSHA256Test >> testPrimitive [
	"primSHA256:bytes:from:to: hashes whole blocks of any object of bytes into a writable WordArray of 8, and fails, changing nothing, on anything else"

	| h0 state block code |
	self skipWithoutPlugin.
	h0 := WordArray withAll: #( 16r6A09E667 16rBB67AE85 16r3C6EF372 16rA54FF53A 16r510E527F 16r9B05688C 16r1F83D9AB 16r5BE0CD19 ).
	"the padded block of 'abc'"
	block := ByteArray new: 64.
	block replaceFrom: 1 to: 4 with: #[ 97 98 99 128 ] startingAt: 1.
	block at: 64 put: 24.
	state := h0 copy.
	self assert: (VMPrimitiveOverrides primSHA256: state bytes: block from: 1 to: 64) == state.
	self assert: (state inject: 0 into: [ :sum :each | (sum bitShift: 32) + each ]) equals: 16rBA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD.
	"from any index, of a ByteString or a read-only ByteArray"
	state := h0 copy.
	VMPrimitiveOverrides primSHA256: state bytes: (self readOnly: (ByteArray new: 3) , block) from: 4 to: 67.
	self assert: (state inject: 0 into: [ :sum :each | (sum bitShift: 32) + each ]) equals: 16rBA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD.
	state := h0 copy.
	VMPrimitiveOverrides primSHA256: state bytes: 'xy' , block asString from: 3 to: 66.
	self assert: (state inject: 0 into: [ :sum :each | (sum bitShift: 32) + each ]) equals: 16rBA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD.
	state := h0 copy.
	self assert: (VMPrimitiveOverrides primSHA256: state bytes: block from: 5 to: 4) == state.
	self assert: state equals: h0.
	code := Object compiler compile: 'code: a bytes: b from: s to: e <primitive: ''primitive_sha256'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	{
		{ h0 copy. block. 1. 63 }.
		{ h0 copy. block. 2. 64 }.
		{ h0 copy. block. 0. 63 }.
		{ h0 copy. block. 1. 128 }.
		{ h0 copy. block. 6. 4 }.
		{ h0 copy. block. 1. nil }.
		{ h0 copy. block. 1.0. 64 }.
		{ h0 copy. block. 1. 2 raisedTo: 70 }.
		{ h0 copy. block asArray. 1. 64 }.
		"a CompiledMethod is bytes for the VM's isBytes, but its first indexable field is NULL"
		{ h0 copy. SHA256 >> #processBuffer:. 1. 64 }.
		{ h0 copy. WordArray new: 16. 1. 64 }.
		{ h0 copy. nil. 1. 64 }.
		{ h0 copy. 3. 1. 64 }.
		{ h0 asArray. block. 1. 64 }.
		{ WordArray new: 7. block. 1. 64 }.
		{ WordArray new: 9. block. 1. 64 }.
		{ DoubleWordArray new: 8. block. 1. 64 }.
		{ ByteArray new: 32. block. 1. 64 }.
		{ nil. block. 1. 64 } } do: [ :arguments |
		| before |
		before := arguments first copy.
		self assert: (code valueWithReceiver: nil arguments: arguments) equals: #( #failed #'bad argument' ).
		self assert: arguments first equals: before ].
	state := self readOnly: h0 copy.
	self assert: (code valueWithReceiver: nil arguments: { state. block. 1. 64 }) equals: #( #failed #'no modification' ).
	self assert: state equals: h0.
	code := Object compiler compile: 'code: a bytes: b from: s <primitive: ''primitive_sha256'' module: ''UtilsPlugin'' error: ec> ^ { #failed. ec }'.
	self assert: (code valueWithReceiver: nil arguments: { h0 copy. block. 1 }) equals: #( #failed #'bad number of arguments' )
]

{ #category : 'tests' }
VMPrimitiveOverridesSHA256Test >> testRandomMessages [
	"Random messages of 0 to 1,100 bytes, each hashed in one of 9 ways: the digests, the streams and the SHA256s are left as Pharo's code leaves them"

	| ways |
	self timeLimit: 120 seconds.
	self skipWithoutPlugin.
	ways := {
		        [ :bytes | [ :sha :keep | sha hashMessage: bytes ] ].
		        [ :bytes | [ :sha :keep | sha hashMessage: bytes asString ] ].
		        [ :bytes | [ :sha :keep | sha hashStream: (keep value: bytes readStream) ] ].
		        [ :bytes | [ :sha :keep | sha hashStream: (keep value: bytes asString readStream) ] ].
		        [ :bytes | [ :sha :keep | sha hashStream: (keep value: (bytes readStream next: bytes size // 3; yourself)) ] ].
		        [ :bytes | [ :sha :keep | sha hashStream: (keep value: (ReadStream on: bytes from: bytes size // 4 + 1 to: bytes size * 3 // 4)) ] ].
		        [ :bytes | [ :sha :keep | sha hashStream: (keep value: (self readOnly: bytes copy) readStream) ] ].
		        [ :bytes | [ :sha :keep | sha hashStream: (keep value: (ReadWriteStream with: bytes copy) reset; yourself) ] ].
		        [ :bytes | [ :sha :keep | sha hashStream: (keep value: (ZnBufferedReadStream on: bytes readStream)) ] ] }.
	0 to: 1100 do: [ :n |
		| bytes way |
		bytes := self bytes: n.
		way := (ways at: n \\ ways size + 1) value: bytes.
		self assert: (self outcomeOf: way) equals: (self pharo: [ self outcomeOf: way ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSHA256Test >> testUsesThePlugin [
	"With the plugin, the overrides hash by the primitive; hidden, or for a subclass's instance, by Pharo's code"

	| sha |
	self skipWithoutPlugin.
	sha := SHA256 new.
	self assert: (sha hashReadStreamByPrimitive: #[ 1 2 3 ] readStream) notNil.
	self assert: (sha initializeTotals; processBlockByPrimitive: (ByteArray new: 64)).
	self assert: (sha instVarNamed: #totals) isNil.
	self assert: (sha hashReadStreamByPrimitive: #[  ] readStream) isNil.
	self assert: (sha hashReadStreamByPrimitive: #( 1 2 3 ) readStream) isNil.
	self assert: (sha hashReadStreamByPrimitive: (ReadWriteStream with: #[ 1 2 3 ]) reset) isNil.
	"a subclass of ReadStream may read otherwise"
	self assert: (sha hashReadStreamByPrimitive: (ReadStream newAnonymousSubclass on: #[ 1 2 3 ])) isNil.
	self deny: (sha processBlockByPrimitive: (ByteArray new: 63)).
	self deny: (sha processBlockByPrimitive: (String new: 64)).
	self pharo: [
		self assert: (sha hashReadStreamByPrimitive: #[ 1 2 3 ] readStream) isNil.
		self deny: (sha initializeTotals; processBlockByPrimitive: (ByteArray new: 64)) ].
	self deny: (SHA256 basicNew processBlockByPrimitive: (ByteArray new: 64)).
	"a subclass may hash otherwise"
	sha := SHA256 newAnonymousSubclass new.
	self assert: (sha hashReadStreamByPrimitive: #[ 1 2 3 ] readStream) isNil.
	self deny: (sha initializeTotals; processBlockByPrimitive: (ByteArray new: 64))
]
