Extension { #name : 'ReadStream' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ReadStream >> primNextNumberMode: mode maxExponent: maxExponent [
	"The number at my position, read as NumberParser reads it (mode 0, nextNumber, with maxExponent; mode 1, nextIntegerBase: 10), and my position after it, when my collection is a ByteString and the number a decimal SmallInteger or Float that the UtilsPlugin reads exactly as NumberParser does. Or nil, my position unchanged, when the primitive failed: other characters (a radix, a scale, a '_', more than a SmallInteger, a subnormal or out of range Float, a rare decimal too close to a tie of two Floats), another collection, or a VM whose UtilsPlugin is older than 1.3 (pharo-vm, docs/UtilsPlugin.md)"

	<primitive: 'primitive_parsenumber' module: 'UtilsPlugin'>
	^ nil
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
ReadStream >> readLimitForOverrides [
	"My readLimit: the index of the last element I read (Pharo 12 has no accessor of it)"

	^ readLimit
]
