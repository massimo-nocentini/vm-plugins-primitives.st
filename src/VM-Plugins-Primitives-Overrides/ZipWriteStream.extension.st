Extension { #name : 'ZipWriteStream' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
ZipWriteStream >> deflateBlock: lastIndex chainLength: chainLength goodMatch: goodMatch [
	"^DeflatePlugin doPrimitive:#primitiveDeflateBlock"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the deflate of the ZipPlugin, which Pharo 12 to 14 call from this method and Pharo 15 no longer has. It writes the literals, distances and frequencies of the receiver as DeflateStream>>#deflateBlock:chainLength:goodMatch: and the encodeLiteral: and encodeMatch:distance: of ZipWriteStream do, for every compression level. That code runs when the VM has no ZipPlugin, and when the primitive fails, before it has changed anything"

	<primitive: 'primitiveDeflateBlock' module: 'ZipPlugin'>
	^super deflateBlock: lastIndex chainLength: chainLength goodMatch: goodMatch
]
