Extension { #name : 'SourceFile' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SourceFile >> nextChunkFromBuffer [
	"My next chunk, read from the buffer of my stream when it is a ZnCharacterReadStream (read only), or nil, having read nothing (VMPrimitiveOverrides class>>#nextChunkFrom:)"

	^ stream class == ZnCharacterReadStream ifTrue: [ stream nextChunkFromBuffer ]
]
