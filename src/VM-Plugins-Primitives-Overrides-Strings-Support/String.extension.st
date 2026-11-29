Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Strings-Support' }
String >> primSplitBytesBy: delimiters inclusive: aBoolean [
	"A new Array of new ByteStrings, my pieces between the bytes of delimiters (an object of bytes): with aBoolean false the maximal runs of other bytes, with aBoolean true every field, empty ones too, but an empty last one; every byte counts, 0 too. Or nil when the primitive failed: a receiver or delimiters that are not objects of bytes (a WideString), aBoolean not a Boolean, no memory (it allocates every piece at once, and grows no space), or a VM without the UtilsPlugin (pharo-vm, docs/UtilsPlugin.md, primitive_strtok_r)"

	<primitive: 'primitive_strtok_r' module: 'UtilsPlugin'>
	^ nil
]

{ #category : '*VM-Plugins-Primitives-Overrides-Strings-Support' }
String >> substringsByMap: map [
	"What String>>#substrings: answers for me, exactly a ByteString or a ByteSymbol, and a CharacterSet whose map is map (a ByteArray of 256: a character below 256 is in the set when its byte is not 0), without the UtilsPlugin: the end of each piece is found by primitiveFindFirstInString of the MiscPrimitivePlugin, the pieces are copied by copyFrom:to:, as in Pharo's code. Each of my characters is read once, in order, and its byte of map once, as Pharo's code sends includes: once for each, so a map that another process changes meanwhile gives an answer that Pharo's code could give. On the interpreter (the WebAssembly VM) it is faster than Pharo's code from 2 characters on (VMPrimitiveStringOverrides class>>#substringsOf:by: sends it for a set it has no bytes of); on Cog it is slower below about 15 characters, and is not sent"

	| size pieces start stop |
	size := self size.
	pieces := (Array new: 10) writeStream.
	start := 1.
	[
	[ start <= size and: [ (map at: (self basicAt: start) + 1) ~= 0 ] ] whileTrue: [ start := start + 1 ].
	start <= size ] whileTrue: [
		stop := ByteString findFirstInString: self inSet: map startingAt: start.
		stop = 0 ifTrue: [ stop := size + 1 ].
		pieces nextPut: (self copyFrom: start to: stop - 1).
		start := stop + 1 ].
	^ pieces contents
]
