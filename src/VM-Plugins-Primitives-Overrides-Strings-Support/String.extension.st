Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Strings-Support' }
String >> primSplitBytesBy: delimiters inclusive: aBoolean [
	"A new Array of new ByteStrings, my pieces between the bytes of delimiters (an object of bytes): with aBoolean false the maximal runs of other bytes, with aBoolean true every field, empty ones too, but an empty last one; every byte counts, 0 too. Or nil when the primitive failed: a receiver or delimiters that are not objects of bytes (a WideString), aBoolean not a Boolean, no memory (it allocates every piece at once, and grows no space), or a VM without the UtilsPlugin (pharo-vm, docs/UtilsPlugin.md, primitive_strtok_r)"

	<primitive: 'primitive_strtok_r' module: 'UtilsPlugin'>
	^ nil
]

{ #category : '*VM-Plugins-Primitives-Overrides-Strings-Support' }
String >> substringsByIncludes: separators [
	"What String>>#substrings: answers, by the messages that Pharo's code sends, in its order: self size once, then for each index self at: and separators includes: of its character, self copyFrom:to: for each piece when its end is found, and self size again for a last piece; so that any separators (another process changing them too) and any error of theirs give the answers of Pharo's code. Only the Array of the pieces differs: it is filled in place (at most half my size, plus one, from at most 10 slots, doubled when full) and copied once at the end, without the WriteStream of Pharo's code, whose creation, nextPut: and contents take 40 to 60 percent of its time on 1 to 4 characters (0.57 to 0.75 times its time on Cog and on the interpreter) and 1 to 10 percent on 20 to 80 characters. Sent by the override for what the UtilsPlugin does not answer"

	| size pieces count start |
	size := self size.
	pieces := Array new: (size + 1 // 2 min: 10).
	count := 0.
	1 to: size do: [ :index |
		(separators includes: (self at: index))
			ifTrue: [
				start ifNotNil: [
					count = pieces size ifTrue: [ pieces := (Array new: count * 2) replaceFrom: 1 to: count with: pieces startingAt: 1; yourself ].
					pieces at: (count := count + 1) put: (self copyFrom: start to: index - 1).
					start := nil ] ]
			ifFalse: [ start ifNil: [ start := index ] ] ].
	start ifNotNil: [
		count = pieces size ifTrue: [ pieces := (Array new: count * 2) replaceFrom: 1 to: count with: pieces startingAt: 1; yourself ].
		pieces at: (count := count + 1) put: (self copyFrom: start to: self size) ].
	^ count = pieces size
		  ifTrue: [ pieces ]
		  ifFalse: [ pieces copyFrom: 1 to: count ]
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
