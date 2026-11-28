Extension { #name : 'ZnEncodedReadStream' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ZnEncodedReadStream >> positionKeepingBuffer: aPosition [
	"What #position: does, my wrapped stream, a ZnBufferedReadStream, moved by ZnBufferedReadStream>>#positionKeepingBuffer: instead of #position: (SourceFile>>#positionKeepingBuffer:): back to the beginning of a code point, nothing peeked"

	stream positionKeepingBuffer: aPosition.
	self encoder ensureAtBeginOfCodePointOnStream: stream.
	peeked := nil
]
