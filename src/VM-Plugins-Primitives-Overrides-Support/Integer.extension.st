Extension { #name : 'Integer' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
Integer >> primDigitGcd: anInteger [
	"The greatest common divisor of the magnitudes of me and anInteger, normalized: a SmallInteger when it fits, else a LargePositiveInteger; 0 when both are 0. Or nil when the primitive failed: anInteger is not an Integer, one of us is a LargeInteger that is not normalized (a zero top byte, or a value that a SmallInteger holds), or the VM's LargeIntegers plugin has no primDigitGcd (pharo-vm, plugins/LargeIntegers: Lehmer's algorithm over 64-bit limbs, or 32-bit ones in WebAssembly)"

	<primitive: 'primDigitGcd' module: 'LargeIntegers'>
	^ nil
]
