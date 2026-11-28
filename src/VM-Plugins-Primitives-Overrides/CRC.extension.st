Extension { #name : 'CRC' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
CRC class >> update: oldCrc from: start to: stop in: aCollection [
	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the CRC-32 of the ZipPlugin, which Pharo 12 to 14 call here and Pharo 15 no longer does. The code after it is Pharo's, the same in Pharo 12 to 15; it runs when the VM has no ZipPlugin, and when the primitive fails (an empty range, a CRC of more than 32 bits, a collection that is not of bytes)"

	<primitive: 'primitiveUpdateGZipCrc32' module: 'ZipPlugin'>
	| newCrc |
	newCrc := oldCrc.
	start to: stop do: [ :i |
		newCrc := (self crc32Table at: ((newCrc bitXor: (aCollection byteAt: i))
				bitAnd: 255) + 1) bitXor: (newCrc bitShift: -8) ].
	^newCrc
]
