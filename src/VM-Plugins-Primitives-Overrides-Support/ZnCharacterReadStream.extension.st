Extension { #name : 'ZnCharacterReadStream' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ZnCharacterReadStream >> nextChunkFromBuffer [
	"My next chunk, read from the buffer of my stream when it is a ZnBufferedReadStream, my encoder a ZnUTF8Encoder and no character peeked but an ASCII one that I can unread, or nil, having read nothing (VMPrimitiveOverrides class>>#nextChunkFrom:). After the chunk I peek, as Pharo's loop does to see whether its terminator is doubled"

	(encoder class == ZnUTF8Encoder and: [ stream class == ZnBufferedReadStream ]) ifFalse: [ ^ nil ].
	"the character that Pharo's loop peeked after the previous chunk, unread when it is an ASCII byte still in the buffer"
	peeked ifNotNil: [
		(peeked asInteger < 128 and: [ stream unread: peeked asInteger ]) ifFalse: [ ^ nil ].
		peeked := nil ].
	^ stream nextChunkFromBuffer ifNotNil: [ :chunk |
		  self peek.
		  chunk ]
]
