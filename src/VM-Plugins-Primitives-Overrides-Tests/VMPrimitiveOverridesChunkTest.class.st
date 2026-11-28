"
I check the override of `ChunkReadStream`'s loop (`#next` in Pharo 14 and later, `#basicNextChunk` in Pharo 12 and 13, where `#next` reads language tags around it): the chunks it reads, the errors it signals and the positions it leaves are those of Pharo's code, which the same override runs with `VMPrimitiveOverrides hidden: true`, on the sources of the image's methods and on random streams read through buffers of every size. Without the SimdUTFPlugin the override always runs Pharo's code, and the comparisons skip.
"
Class {
	#name : 'VMPrimitiveOverridesChunkTest',
	#superclass : 'TestCase',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesChunkTest >> bytesOf: pieces [
	"The bytes of pieces: Strings, encoded as UTF-8, and ByteArrays, as they are"

	^ ByteArray streamContents: [ :stream |
		  pieces do: [ :each |
			  stream nextPutAll: (each isString
					   ifTrue: [ each utf8Encoded ]
					   ifFalse: [ each ]) ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesChunkTest >> chunksOf: bytes bufferSize: size [
	"What ChunkReadStream reads from bytes, chunk after chunk to the end or to the first error, through a ZnBufferedReadStream of size bytes: each chunk with its class, then the position of the character stream, and whether it is at its end"

	| characters chunks answers |
	characters := ZnCharacterReadStream
		              on: ((ZnBufferedReadStream on: bytes readStream)
				               sizeBuffer: size;
				               yourself)
		              encoding: 'utf8'.
	chunks := ChunkReadStream on: characters.
	answers := OrderedCollection new.
	[
	| chunk |
	chunk := [ chunks next ]
		         on: Error
		         do: [ :error |
			         answers add: { #error. error class }.
			         ^ answers ].
	answers add: {
			chunk.
			chunk class.
			characters position.
			characters atEnd }.
	characters atEnd or: [ answers size > 64 ] ] whileFalse.
	^ answers
]

{ #category : 'helpers' }
VMPrimitiveOverridesChunkTest >> pharo: aBlock [

	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: false ]
]

{ #category : 'data' }
VMPrimitiveOverridesChunkTest >> pieces [
	"What the random streams are made of: plain text, terminators, separators, characters of 2, 3 and 4 bytes, a byte order mark, and bytes that are not UTF-8 (a lone continuation byte, an overlong, a surrogate, a truncated sequence, 255)"

	^ {
		  'abc'.
		  'x'.
		  'printOn: aStream'.
		  '!'.
		  '!!'.
		  ' '.
		  String tab.
		  String cr.
		  String lf.
		  String crlf.
		  (String with: (Character value: 12)).
		  (String with: (Character value: 160)).
		  'é'.
		  (String with: (Character value: 16r20AC)).
		  (String with: (Character value: 16r1F600)).
		  (String with: (Character value: 16rFEFF)).
		  #[ 16r80 ].
		  #[ 16rC0 16r80 ].
		  #[ 16rED 16rA0 16r80 ].
		  #[ 16rE2 16r82 ].
		  #[ 255 ] }
]

{ #category : 'running' }
VMPrimitiveOverridesChunkTest >> setUp [

	super setUp.
	VMPrimitiveOverrides hidden: false
]

{ #category : 'running' }
VMPrimitiveOverridesChunkTest >> tearDown [

	VMPrimitiveOverrides hidden: false.
	super tearDown
]

{ #category : 'tests' }
VMPrimitiveOverridesChunkTest >> testChunks [
	"Streams made of chosen chunks, through buffers of every size from 1 byte"

	| latin euro smile bom |
	VMPrimitiveOverrides hasSimdUTF ifFalse: [ ^ self skip: 'the VM has no SimdUTFPlugin' ].
	latin := String with: (Character value: 233).
	euro := String with: (Character value: 16r20AC).
	smile := String with: (Character value: 16r1F600).
	bom := String with: (Character value: 16rFEFF).
	{ #( 'abc!' ). #( '!' ). #( '' ). #( 'abc' ). #( '  abc!def!' ). #( 'a!!b!' ). #( '!!!' ). #( '!!!!!' ). #( 'a!!' ).
	  { latin. '!' }. { 'a'. euro. 'b!c!' }. { 'x'. smile. 'y!' }. { 'a'. bom. 'b!' }. { bom. 'abc!' }. { 'abc!'. bom }. { 'q!'. bom. '!x!' }. { 'a!!'. bom. 'b!c!' }. { 'a!'. bom. bom. '!b!' }. { 'a!'. bom. 'b!' }.
	  #( '  ' ). #( ' !' ). #( 'abc! ' ). #( 'abc!!' ) } do: [ :each |
		| bytes |
		bytes := self bytesOf: each.
		(1 to: bytes size + 2) , #( 4096 ) do: [ :size |
			self
				assert: (self chunksOf: bytes bufferSize: size)
				equals: (self pharo: [ self chunksOf: bytes bufferSize: size ]) ] ].
	{ #[ 97 33 16r80 33 ]. #[ 97 16rC0 16r80 33 ]. #[ 97 16rED 16rA0 16r80 33 ]. #[ 97 16rE2 16r82 33 ]. #[ 97 33 16rE2 16r82 ]. #[ 255 33 ] } do: [ :bytes |
		(1 to: bytes size + 2) , #( 4096 ) do: [ :size |
			self
				assert: (self chunksOf: bytes bufferSize: size)
				equals: (self pharo: [ self chunksOf: bytes bufferSize: size ]) ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesChunkTest >> testFastPath [
	"The override reads a chunk in the buffer itself, and leaves the stream as Pharo's code does: after the terminator, the next character peeked"

	| characters chunk |
	VMPrimitiveOverrides hasSimdUTF ifFalse: [ ^ self skip: 'the VM has no SimdUTFPlugin' ].
	characters := ZnCharacterReadStream on: (ZnBufferedReadStream on: (self bytesOf: #( '  a!!b€!def!' )) readStream) encoding: 'utf8'.
	chunk := VMPrimitiveOverrides nextChunkFrom: characters.
	self assert: chunk equals: 'a!b' , (String with: (Character value: 16r20AC)).
	self assert: chunk class equals: WideString.
	self assert: characters position equals: 10.
	self assert: characters peek equals: $d.
	self assert: (VMPrimitiveOverrides nextChunkFrom: characters) equals: 'def'.
	self assert: characters atEnd.
	"a chunk that does not end in the buffer, a character peeked that is not ASCII, or the code of Pharo asked for: nil, nothing read; an ASCII character peeked is read again"
	characters := ZnCharacterReadStream on: ((ZnBufferedReadStream on: 'abcdef!' asByteArray readStream) sizeBuffer: 4; yourself) encoding: 'utf8'.
	self assert: (VMPrimitiveOverrides nextChunkFrom: characters) isNil.
	self assert: characters position equals: 0.
	self assert: characters next equals: $a.
	characters := ZnCharacterReadStream on: (ZnBufferedReadStream on: 'abc!' asByteArray readStream) encoding: 'utf8'.
	characters peek.
	self assert: (VMPrimitiveOverrides nextChunkFrom: characters) equals: 'abc'.
	characters := ZnCharacterReadStream on: (ZnBufferedReadStream on: (self bytesOf: { String with: (Character value: 233). 'abc!' }) readStream) encoding: 'utf8'.
	characters peek.
	self assert: (VMPrimitiveOverrides nextChunkFrom: characters) isNil.
	self assert: characters next equals: (Character value: 233).
	self assert: (self pharo: [ VMPrimitiveOverrides nextChunkFrom: characters ]) isNil.
	self assert: (VMPrimitiveOverrides nextChunkFrom: 'abc!' readStream) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesChunkTest >> testLanguageTags [
	"A chunk followed by a ]lang[ tag: in Pharo 12 and 13, Pharo's ChunkReadStream>>#next reads the tag and its runs with the chunk (#parseLangTagFor:) and answers a WideString; in Pharo 14 and later, the tag is a chunk of its own. The same either way, through buffers of several sizes"

	| bytes chunks |
	bytes := self bytesOf: #( 'abc!]lang[(3)0!rest!' ).
	#( 1 4 7 16 4096 ) do: [ :size |
		chunks := self chunksOf: bytes bufferSize: size.
		self assert: chunks equals: (self pharo: [ self chunksOf: bytes bufferSize: size ]).
		SystemVersion current major <= 13
			ifTrue: [
				self assert: (chunks collect: [ :each | each first: 2 ]) asArray equals: {
						{ 'abc'. WideString }.
						{ 'rest'. ByteString } } ]
			ifFalse: [
				self assert: (chunks collect: [ :each | each first ]) asArray equals: #( 'abc' ']lang[(3)0' 'rest' ) ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesChunkTest >> testOverrideIsPresent [

	| selector package |
	SystemVersion current major <= 13
		ifTrue: [
			selector := #basicNextChunk.
			package := 'VM-Plugins-Primitives-Overrides-Pharo12' ]
		ifFalse: [
			selector := #next.
			package := 'VM-Plugins-Primitives-Overrides-Pharo14' ].
	self assert: (ChunkReadStream >> selector) package name equals: package
]

{ #category : 'tests' }
VMPrimitiveOverridesChunkTest >> testRandomChunks [
	"Random streams of the pieces, through buffers of random sizes"

	| random |
	VMPrimitiveOverrides hasSimdUTF ifFalse: [ ^ self skip: 'the VM has no SimdUTFPlugin' ].
	random := Random seed: 20261128.
	1 to: 400 do: [ :n |
		| pieces bytes size |
		pieces := (1 to: (random nextInteger: 24)) collect: [ :i |
			          | piece |
			          piece := self pieces atRandom: random.
			          "mostly valid text, so that most streams have chunks to read after the first"
			          (piece isString not and: [ (random nextInteger: 4) > 1 ])
				          ifTrue: [ 'q' ]
				          ifFalse: [ piece ] ].
		bytes := self bytesOf: pieces.
		size := #( 1 2 3 5 8 13 64 4096 ) atRandom: random.
		self
			assert: (self chunksOf: bytes bufferSize: size)
			equals: (self pharo: [ self chunksOf: bytes bufferSize: size ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesChunkTest >> testSourcesOfMethods [
	"The sources of the methods of one class in 8, read from the .sources and .changes files, as the browsers read them; most go through the buffer"

	| classes methods fast |
	VMPrimitiveOverrides hasSimdUTF ifFalse: [ ^ self skip: 'the VM has no SimdUTFPlugin' ].
	classes := (Smalltalk globals allClasses asSortedCollection: [ :a :b | a name <= b name ]) asArray.
	methods := OrderedCollection new.
	1 to: classes size by: 8 do: [ :i |
		methods
			addAll: (classes at: i) methods;
			addAll: (classes at: i) class methods ].
	methods := methods select: [ :each | each sourcePointer notNil and: [ each sourcePointer > 0 ] ].
	self assert: methods size > 1000.
	fast := 0.
	methods do: [ :each |
		| source |
		source := SourceFiles sourceCodeAt: each sourcePointer.
		self assert: source equals: (self pharo: [ SourceFiles sourceCodeAt: each sourcePointer ]).
		self assert: source class equals: (self pharo: [ SourceFiles sourceCodeAt: each sourcePointer ]) class.
		(SourceFiles
			 readStreamAt: each sourcePointer
			 ifPresent: [ :stream | VMPrimitiveOverrides nextChunkFrom: stream ]
			 ifAbsent: [ nil ]) ifNotNil: [ :chunk |
			self assert: chunk equals: source.
			fast := fast + 1 ] ].
	self assert: fast * 10 > (methods size * 9)
]
