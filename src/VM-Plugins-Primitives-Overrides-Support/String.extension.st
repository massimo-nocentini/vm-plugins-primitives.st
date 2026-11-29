Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
String >> primSplitBytesBy: delimiters inclusive: aBoolean [
	"A new Array of new ByteStrings, my pieces between the bytes of delimiters (an object of bytes): with aBoolean false the maximal runs of other bytes, with aBoolean true every field, empty ones too, but an empty last one; every byte counts, 0 too. Or nil when the primitive failed: a receiver or delimiters that are not objects of bytes (a WideString), aBoolean not a Boolean, no memory, or a VM without the UtilsPlugin (pharo-vm, docs/UtilsPlugin.md, primitive_strtok_r)"

	<primitive: 'primitive_strtok_r' module: 'UtilsPlugin'>
	^ nil
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
String >> substringsByCharacterSet: aCharacterSet [
	"What String>>#substrings: answers for me, exactly a ByteString or a ByteSymbol, and aCharacterSet, exactly a CharacterSet, whose includes: of a character below 256 reads its map: an Array of my maximal runs of characters not in it, copied by the UtilsPlugin from the bytes of the set (VMPrimitiveOverrides class>>#bytesOfCharacterSet:); nil when the primitive fails or the map of the set is not kept yet (bytesOfCharacterSet: keeps it now): Pharo's code must answer"

	^ (VMPrimitiveOverrides bytesOfCharacterSet: aCharacterSet) ifNotNil: [ :bytes |
		  self primSplitBytesBy: bytes inclusive: false ]
]
