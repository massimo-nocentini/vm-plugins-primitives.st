Extension { #name : 'SourceFile' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SourceFile >> getPreambleAt: startingPosition [
	"Search backwards from byte startingPosition in my stream for a method preamble and return it.
	A method preamble looks like: MyClass methodsFor: 'test' stamp: 'author 1/27/2019 12:27'
	but with exclamation marks ($!) around it (the contents excluding the $!'s is returned).
	startingPosition should be set one position before the closing $!"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): when I am read only and my stream reads through a ZnBufferedReadStream, the bytes after the last $! are found in its buffer, filled at most once for each 512 bytes back (SourceFile>>#preambleFromBufferAt:); the loop below moves back one byte at a time, and every step before the start of the buffer refills it (64 KB). The same bytes are decoded by the same encoder, and the binary stream is left at the same position. When no $! is found, the bytes that the loop below reads then are answered the same way. Pharo's code below, unchanged, runs when the bytes up to startingPosition are not all in the file, or when I am not read only"

	| characterReadStream binaryStream encoder position |
	(self preambleFromBufferAt: startingPosition) ifNotNil: [ :preamble | ^ preamble ].
	"I hold either a ZnCharacterReadStream or a ZnCharacterReadWriteStream (see #tryOpenReadOnly:)
	Use #isReadOnly and #readOnlyCopy to access the ZnCharacterReadStream in both cases"
	characterReadStream := self isReadOnly ifTrue: [ stream ] ifFalse: [ stream readOnlyCopy ].
	"Access the binary read stream wrapped by the character read stream"
	binaryStream := characterReadStream wrappedStream.
	"Access the encoder held by the character read stream"
	encoder := characterReadStream encoder.
	"Search backwards for the previous occurrence of $!
	Although the underlying encoding is UTF-8 we can still operate/move at the byte level
	since $! code 33 cannot occur in code points encoded using 2, 3 or 4 bytes"
	position := startingPosition.
	[ position >= 0
		and: [
			binaryStream position: position.
			binaryStream next ~= 33 "$!" ] ]
		whileTrue: [ position := position - 1 ].
	"Now that we found the byte range, extract and decode it"
	^ encoder decodeBytes: (binaryStream next: startingPosition - position)
]
