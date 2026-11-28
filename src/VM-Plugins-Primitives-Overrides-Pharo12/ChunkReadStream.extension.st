Extension { #name : 'ChunkReadStream' }

{ #category : '*VM-Plugins-Primitives-Overrides-Pharo12' }
ChunkReadStream >> basicNextChunk [
	"Answer the contents of the receiver, up to the next terminator character. Doubled terminators indicate an embedded terminator character."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides-Pharo12): when the decorated stream is a SourceFile or a ZnCharacterReadStream reading UTF-8 through a ZnBufferedReadStream, and the chunk is in the buffer, VMPrimitiveOverrides class>>#nextChunkFrom: finds its end with primitiveIndexOfAsciiInString and decodes it with the SimdUTFPlugin; else Pharo's code below, unchanged, reads it"

	| out ch |
	(VMPrimitiveOverrides nextChunkFrom: decoratedStream) ifNotNil: [ :chunk | ^ chunk ].
	out := (String new: 1000) writeStream.
	self skipSeparators.
	[ (ch := decoratedStream next) isNil ]
		whileFalse: [
			ch == self terminatorMark
				ifTrue: [
					decoratedStream peek == self terminatorMark
						ifTrue: [ decoratedStream next	"skip doubled terminator" ]
						ifFalse: [ ^ out contents	"terminator is not doubled; we're done!" ] ].
			out nextPut: ch ].
	^ out contents
]
