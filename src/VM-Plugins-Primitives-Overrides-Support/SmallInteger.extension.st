Extension { #name : 'SmallInteger' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
SmallInteger >> primPrintBase: base length: length mode: mode [
	"A new ByteString of me in base (2 to 36), as Pharo's printing writes me: mode 0, at least length characters, spaces before the sign (printOn:base:length:padded: false); mode 1, at least length characters, zeros after the sign (padded: true); mode 2, exactly length digits, zeros first, when 0 <= self < (base raisedTo: length) (printStringBase:nDigits:). Or nil when the primitive failed: an argument out of these ranges, or a VM whose UtilsPlugin is older than 1.2 (pharo-vm, docs/UtilsPlugin.md)"

	<primitive: 'primitive_printinteger' module: 'UtilsPlugin'>
	^ nil
]
