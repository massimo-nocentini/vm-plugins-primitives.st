Extension { #name : 'RxMatchOptimizer' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
RxMatchOptimizer >> prefixTester [

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind every search of a regex that begins with one of several characters ([a-z], [0-9], a|b...), which tries the block it answers at every position: for two or more prefixes (after the upper case when the case is ignored), the fast path answers the block of prefixMapTesterOn:, which looks the characters up in the prefixes as the block of the code below does, for its first 15 calls, then, when all the prefixes are Characters of code below 256, in a map of 256 bytes (prefixMapOf:). The map is built only for a matcher that tries many positions, so that building a matcher costs the same as with the code below. The choice is made when the matcher is built; Pharo's code below, unchanged, runs when VMPrimitiveOverrides hidden"

	| p prefixChar |
	(VMPrimitiveOverrides hidden not and: [ prefixes size > 1 ]) ifTrue: [
		| characters |
		characters := self optimizeSet: prefixes.
		ignoreCase ifTrue: [ characters := characters collect: [ :each | each asUppercase ] ].
		characters size > 1 ifTrue: [ ^ self prefixMapTesterOn: characters ] ].
	prefixes isEmpty ifTrue: [^nil].
	p := self optimizeSet: prefixes. "also allows copying closures"
	ignoreCase ifTrue: [p := p collect: [:each | each asUppercase]].
	^p size = 1 "might be a pretty common case"
		ifTrue:
			[prefixChar := p first.
			ignoreCase
				ifTrue: [[:char :matcher | char sameAs: prefixChar]]
				ifFalse: [[:char :matcher | char = prefixChar]]]
		ifFalse:
			[ignoreCase
				ifTrue: [[:char :matcher | p includes: char asUppercase]]
				ifFalse: [[:char :matcher | p includes: char]]]
]
