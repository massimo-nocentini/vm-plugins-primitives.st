Extension { #name : 'RxMatchOptimizer' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatchOptimizer >> prefixMapOf: characters [
	"A ByteArray of 256 bytes whose byte at the code of a character plus 1 is 1 when the character is one of characters, else 0; or nil when one of characters is not a Character of code below 256 (the override of prefixTester then keeps Pharo's block)"

	| map |
	map := ByteArray new: 256.
	characters do: [ :each |
		(each isCharacter and: [ each asInteger < 256 ]) ifFalse: [ ^ nil ].
		map at: each asInteger + 1 put: 1 ].
	^ map
]
