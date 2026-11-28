Extension { #name : 'ZnBufferedReadStream' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ZnBufferedReadStream >> keepBuffer [
	"My buffer kept, the stream under me set again to its own position (SourceFile>>#keepBuffer): a file stream then forgets the end of the file it may have met (libc's end-of-file flag, which BinaryFileStream>>#atEnd reports until the next seek, even after the file has grown) and what it read ahead, so that reads past the end of my buffer see the bytes appended to the file since"

	stream position: stream position
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ZnBufferedReadStream >> nextChunkFromBuffer [
	"The next chunk of my bytes as UTF-8, as ChunkReadStream>>#next reads it from a ZnCharacterReadStream on me: separators skipped, up to a $! that is not doubled, each doubled $! read as one, then my position after that $!. Nil, with my position where it was, when the chunk and the byte after its $! (if any) are not all in my buffer, when that byte may begin a U+FEFF, or when the chunk is not valid UTF-8 or holds a U+FEFF (VMPrimitiveOverrides class>>#decodeUTF8:from:to:): ChunkReadStream's code must read it then. Byte 33 ($!) is never part of a longer UTF-8 sequence, and the separators (Character>>#isSeparator) are all ASCII"

	| start byte index bang escapes chunk |
	position > limit ifTrue: [ self nextBuffer ].
	start := position.
	[ start <= limit and: [
		  (byte := buffer at: start) == 32 or: [
			  byte == 13 or: [ byte == 9 or: [ byte == 10 or: [ byte == 12 ] ] ] ] ] ] whileTrue: [ start := start + 1 ].
	index := start.
	[
	bang := ByteString indexOfAscii: 33 inString: buffer startingAt: index.
	(bang >= start and: [ bang <= limit ]) ifFalse: [ ^ nil ].
	bang = limit
		ifTrue: [
			"the last byte of the buffer: a terminator only when the stream has no more"
			stream atEnd ifFalse: [ ^ nil ].
			false ]
		ifFalse: [
			"(a U+FEFF, which ZnUTF8Encoder skips even when it peeks, may hide or make a doubled $!)"
			(byte := buffer at: bang + 1) == 16rEF ifTrue: [ ^ nil ].
			byte == 33 ] ] whileTrue: [
		(escapes ifNil: [ escapes := OrderedCollection new ]) add: bang.
		index := bang + 2 ].
	chunk := escapes
		         ifNil: [ VMPrimitiveOverrides decodeUTF8: buffer from: start to: bang - 1 ]
		         ifNotNil: [
			         | bytes from to |
			         bytes := ByteArray new: bang - start - escapes size.
			         from := start.
			         to := 1.
			         escapes do: [ :each |
				         bytes replaceFrom: to to: to + each - from with: buffer startingAt: from.
				         to := to + each - from + 1.
				         from := each + 2 ].
			         bytes replaceFrom: to to: bytes size with: buffer startingAt: from.
			         VMPrimitiveOverrides decodeUTF8: bytes from: 1 to: bytes size ].
	chunk ifNil: [ ^ nil ].
	position := bang + 1.
	^ chunk
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ZnBufferedReadStream >> unread: aByte [
	"Whether I moved back over aByte, the byte I read last, still in my buffer (VMPrimitiveOverrides class>>#nextChunkFrom:)"

	(position > 1 and: [ position - 1 <= limit and: [ (buffer at: position - 1) == aByte ] ]) ifFalse: [ ^ false ].
	position := position - 1.
	^ true
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ZnBufferedReadStream >> preambleBytesUpTo: stop [
	"The bytes that SourceFile>>#getPreambleAt: reads from me for its startingPosition stop (a 0-based position): those after the last $! (byte 33) at or before stop, up to the byte at stop, and my position then after them, as Pharo's loop leaves it. The $! is looked for backwards in my buffer, over windows of 512 bytes (at most my buffer's size), and my buffer is filled at most once for each window: Pharo's loop moves back one byte at a time, and refills my buffer at every step before its start. Nil, my position anywhere (Pharo's loop sets it first), when no byte from 0 to stop is a $!, or when I end before stop"

	| span high low start index |
	stop < 0 ifTrue: [ ^ nil ].
	span := buffer size min: 512.
	high := stop.
	[
	low := high - span + 1 max: 0.
	self position: low.
	"start: the position of the first byte of my buffer"
	start := stream position - limit.
	high - start < limit ifFalse: [
		"the window does not end in my buffer: fill it from low"
		stream position = low ifFalse: [ stream position: low ].
		self nextBuffer.
		start := low.
		high - low < limit ifFalse: [ ^ nil ] ].
	index := high - start + 1.
	[ index > (low - start) and: [ (buffer at: index) ~~ 33 ] ] whileTrue: [ index := index - 1 ].
	index > (low - start) ] whileFalse: [
		low = 0 ifTrue: [ ^ nil ].
		high := low - 1 ].
	"the $! is at the position start + index - 1 of the file"
	position := index + 1.
	^ self next: stop - (start + index - 1)
]
