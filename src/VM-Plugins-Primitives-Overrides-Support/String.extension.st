Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
String >> primSplitBytesBy: delimiters inclusive: aBoolean [
	"A new Array of new ByteStrings, my pieces between the bytes of delimiters (an object of bytes): with aBoolean false the maximal runs of other bytes, with aBoolean true every field, empty ones too, but an empty last one; every byte counts, 0 too. Or nil when the primitive failed: a receiver or delimiters that are not objects of bytes (a WideString), aBoolean not a Boolean, no memory, or a VM without the UtilsPlugin (pharo-vm, docs/UtilsPlugin.md, primitive_strtok_r)"

	<primitive: 'primitive_strtok_r' module: 'UtilsPlugin'>
	^ nil
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
String >> substringsBySeparatorBytes: separators [
	"What String>>#substrings: answers, an Array of my maximal runs of characters not in separators, copied by the UtilsPlugin when Pharo's code would answer the same: I am exactly a ByteString or a ByteSymbol (whose copyFrom:to: answers a ByteString), and separators exactly a ByteString or a ByteSymbol (whose includes: tests the characters, by indexOf:) or a CharacterSet (whose includes: of a character below 256 reads its map: VMPrimitiveOverrides class>>#bytesOfCharacterSet:). Else, or when the primitive fails, nil: Pharo's code must answer"

	| class |
	class := self class.
	(class == ByteString or: [ class == ByteSymbol ]) ifFalse: [ ^ nil ].
	class := separators class.
	(class == ByteString or: [ class == ByteSymbol ]) ifTrue: [
		^ self primSplitBytesBy: separators inclusive: false ].
	class == CharacterSet ifTrue: [
		^ (VMPrimitiveOverrides bytesOfCharacterSet: separators) ifNotNil: [ :bytes |
			  self primSplitBytesBy: bytes inclusive: false ] ].
	^ nil
]
