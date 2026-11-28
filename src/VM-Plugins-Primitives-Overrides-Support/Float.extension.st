Extension { #name : 'Float' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
Float >> primPrintMode: mode [
	"A new ByteString of me in base 10, as Pharo prints me with its exact policy: mode 0, as absPrintExactlyOn:base: 10 (for me > 0); mode 1, as printOn:base: 10 (the sign, '0.0' and '-0.0' too). Or nil when the primitive failed: an infinity, a NaN, mode 0 and me not > 0, another mode, or a VM whose UtilsPlugin is older than 1.3 (pharo-vm, docs/UtilsPlugin.md)"

	<primitive: 'primitive_printfloat' module: 'UtilsPlugin'>
	^ nil
]
