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
