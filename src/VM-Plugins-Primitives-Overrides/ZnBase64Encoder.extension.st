Extension { #name : 'ZnBase64Encoder' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
ZnBase64Encoder >> decode: string [
	"Decode a Base64 encoded string and return the resulting byte array"

	"Override of Zinc's method (VM-Plugins-Primitives-Overrides): the SimdUTFPlugin decodes string when SimdUTF answers it as my decode:to: does (simdUTFBase64DecodeOptionsFor:); else, and when the primitive fails, Zinc's code below, unchanged, runs"

	(string isByteString and: [ VMPrimitiveOverrides usesSimdUTF ]) ifTrue: [
		(self simdUTFBase64DecodeOptionsFor: string) ifNotNil: [ :options |
			(VMPrimitiveOverrides base64Decode: string options: options)
				ifNotNil: [ :bytes | ^ bytes ] ] ].
	^ ByteArray
		new: (self byteCountFor: string)
		streamContents: [ :byteStream |
			self decode: string readStream to: byteStream ]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
ZnBase64Encoder >> encode: byteArray [
	"Encode byteArray using Base64 encoding and return the resulting string"

	"Override of Zinc's method (VM-Plugins-Primitives-Overrides): the SimdUTFPlugin encodes a ByteArray when my configuration is one that SimdUTF writes as my encode:to: does (simdUTFBase64EncodeOptions); else, and when the primitive fails, Zinc's code below, unchanged, runs"

	(byteArray class == ByteArray and: [ VMPrimitiveOverrides usesSimdUTF ]) ifTrue: [
		self simdUTFBase64EncodeOptions ifNotNil: [ :options |
			(VMPrimitiveOverrides
				 base64Encode: byteArray
				 options: options first
				 lineLength: (options at: 2)
				 lineEnd: (options at: 3)) ifNotNil: [ :encoded | ^ encoded ] ] ].
	^ String
		new: (self characterCountFor: byteArray)
		streamContents: [ :stringStream |
			self encode: byteArray readStream to: stringStream ]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
ZnBase64Encoder >> simdUTFBase64Alphabet [
	"1 when my alphabet is the standard one, 2 when it is the URL one (- and _ for + and /), else nil"

	(alphabet == DefaultAlphabet or: [ alphabet = DefaultAlphabet ]) ifTrue: [ ^ 1 ].
	^ (alphabet size = 64 and: [
		   (alphabet at: 63) = $- and: [
			   (alphabet at: 64) = $_ and: [ (alphabet first: 62) = (DefaultAlphabet first: 62) ] ] ])
		  ifTrue: [ 2 ]
		  ifFalse: [ nil ]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
ZnBase64Encoder >> simdUTFBase64DecodeOptionsFor: string [
	"The options of SimdUTF's base64 (docs/SimdUTF.md) with which it decodes the ByteString string as my decode:to: does, or nil when it might not.
	decode:to: skips white space only between quads, reads each quad as four characters, stops a quad at its first padding character and goes on with the next quad, and, when lenient, takes a last quad of two or three characters; SimdUTF skips white space anywhere and refuses padding before the end.
	So string must be: characters of my alphabet, then at most the padding of the last quad (one or two padding characters after three or two of the alphabet), with runs of white space (space, tab, line feed, form feed, carriage return, which both skip, when my whitespace mode allows white space) only where a quad ends; four characters per quad at the end when strict, a last quad of two or three characters at least when lenient"

	| alphabetIndex maps outside notWhite size position count index run |
	(padding isNil or: [ padding = $= ]) ifFalse: [ ^ nil ].
	alphabetIndex := self simdUTFBase64Alphabet ifNil: [ ^ nil ].
	maps := VMPrimitiveOverrides base64Maps.
	outside := maps at: alphabetIndex.
	notWhite := maps at: 3.
	size := string size.
	position := 1.
	count := 0.
	[
	index := ByteString
		         findFirstInString: string
		         inSet: outside
		         startingAt: position.
	index = 0 ] whileFalse: [
		count := count + (index - position).
		(padding notNil and: [ (string at: index) = padding ])
			ifTrue: [
				run := 1.
				[ index + run <= size and: [ (string at: index + run) = padding ] ]
					whileTrue: [ run := run + 1 ].
				((count \\ 4 = 2 and: [ run <= 2 ]) or: [ count \\ 4 = 3 and: [ run = 1 ] ])
					ifFalse: [ ^ nil ].
				count := count + run.
				index + run > size ifTrue: [
					^ (strict not or: [ count \\ 4 = 0 ])
						  ifTrue: [ self simdUTFBase64Options: alphabetIndex ]
						  ifFalse: [ nil ] ].
				"a complete last quad, then white space only"
				(count \\ 4 = 0 and: [
					 whitespace notNil and: [
						 (ByteString
							  findFirstInString: string
							  inSet: notWhite
							  startingAt: index + run) = 0 ] ]) ifFalse: [ ^ nil ].
				^ self simdUTFBase64Options: alphabetIndex ]
			ifFalse: [
				(whitespace notNil and: [ (notWhite at: (string at: index) asInteger + 1) = 0 ])
					ifFalse: [ ^ nil ].
				count \\ 4 = 0 ifFalse: [ ^ nil ].
				position := ByteString
					            findFirstInString: string
					            inSet: notWhite
					            startingAt: index.
				position = 0 ifTrue: [ ^ self simdUTFBase64Options: alphabetIndex ] ] ].
	count := count + (size - position + 1).
	^ (strict
		   ifTrue: [ count \\ 4 = 0 ]
		   ifFalse: [ count \\ 4 ~= 1 ])
		  ifTrue: [ self simdUTFBase64Options: alphabetIndex ]
		  ifFalse: [ nil ]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
ZnBase64Encoder >> simdUTFBase64Options: alphabetIndex [
	"SU_B64_STANDARD (0), SU_B64_STANDARD_NO_PADDING (2), SU_B64_URL (1) or SU_B64_URL_PADDED (3)"

	^ alphabetIndex = 1
		  ifTrue: [
			  padding
				  ifNil: [ 2 ]
				  ifNotNil: [ 0 ] ]
		  ifFalse: [
			  padding
				  ifNil: [ 1 ]
				  ifNotNil: [ 3 ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
ZnBase64Encoder >> simdUTFBase64EncodeOptions [
	"{ options. line length (0: no lines). line end (0 LF, 1 CR, 2 CRLF) } of SimdUTF's base64 (docs/SimdUTF.md) with which it writes what my encode:to: writes, or nil when there are none: my alphabet the standard or the URL one, padding = or none, lines of a multiple of 4 characters ended by LF, CR or CRLF (encode:to: ends a line when its count of characters reaches lineLength, which happens only for a multiple of 4; SimdUTF ends lines by the same rule)"

	| alphabetIndex end |
	(padding isNil or: [ padding = $= ]) ifFalse: [ ^ nil ].
	alphabetIndex := self simdUTFBase64Alphabet ifNil: [ ^ nil ].
	lineLength ifNil: [
		^ {
			  (self simdUTFBase64Options: alphabetIndex).
			  0.
			  0 } ].
	(lineLength isInteger and: [
		 lineLength > 0 and: [ lineLength \\ 4 = 0 and: [ lineLength < (1 bitShift: 30) ] ] ])
		ifFalse: [ ^ nil ].
	end := #( #lf #cr #crlf )
		       detect: [ :each | lineEnd = (String perform: each) ]
		       ifNone: [ ^ nil ].
	^ {
		  (self simdUTFBase64Options: alphabetIndex).
		  lineLength.
		  (#( #lf #cr #crlf ) indexOf: end) - 1 }
]
