Extension { #name : 'SourceFile' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SourceFile >> positionKeepingBuffer: aPosition [
	"Sent instead of #discardBuffer and #position: (VMPrimitiveOverrides class>>#readStreamOf:files:queue:atFileIndex:atPosition:ifPresent:ifAbsent:): when my stream is a ZnCharacterReadStream reading through a ZnBufferedReadStream, its buffer is kept when aPosition lies in it (ZnEncodedReadStream>>#positionKeepingBuffer:); else the buffer is discarded and my stream moved, as Pharo does"

	(stream class == ZnCharacterReadStream and: [ stream wrappedStream class == ZnBufferedReadStream ]) ifFalse: [
		self discardBuffer.
		^ self position: aPosition ].
	stream positionKeepingBuffer: aPosition
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SourceFile >> nextChunkFromBuffer [
	"My next chunk, read from the buffer of my stream when it is a ZnCharacterReadStream (read only), or nil, having read nothing (VMPrimitiveOverrides class>>#nextChunkFrom:)"

	^ stream class == ZnCharacterReadStream ifTrue: [ stream nextChunkFromBuffer ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SourceFile >> preambleFromBufferAt: startingPosition [
	"What SourceFile>>#getPreambleAt: answers, read from the buffer of my stream when I am read only and my stream reads through a ZnBufferedReadStream (ZnBufferedReadStream>>#preambleBytesUpTo:), the bytes decoded by my stream's encoder; or nil, when Pharo's code must read it: when VMPrimitiveOverrides hidden, when I am not read only or my stream reads otherwise, or when the file ends before startingPosition"

	VMPrimitiveOverrides hidden ifTrue: [ ^ nil ].
	(self isReadOnly and: [ stream wrappedStream class == ZnBufferedReadStream ]) ifFalse: [ ^ nil ].
	^ (stream wrappedStream preambleBytesUpTo: startingPosition) ifNotNil: [ :bytes |
		  stream encoder decodeBytes: bytes ]
]
