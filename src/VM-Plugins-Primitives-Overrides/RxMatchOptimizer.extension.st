Extension { #name : 'RxMatchOptimizer' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
RxMatchOptimizer >> prefixTester [

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind every search of a regex that begins with one of several characters ([a-z], [0-9], a|b...), which tries the block it answers at every position: for two or more prefixes (after the upper case when the case is ignored), all Characters of code below 256, the fast path answers a block that looks the character (in upper case when the case is ignored) up in a map of 256 bytes (prefixMapOf:) instead of the Set or Array of the prefixes. It answers what the block of the code below answers: a Character above 255 is none of them, and any other object is looked up in the prefixes. The choice is made when the matcher is built; Pharo's code below, unchanged, runs when VMPrimitiveOverrides hidden"

	| p prefixChar |
	(VMPrimitiveOverrides hidden not and: [ prefixes size > 1 ]) ifTrue: [
		| characters |
		characters := self optimizeSet: prefixes.
		ignoreCase ifTrue: [ characters := characters collect: [ :each | each asUppercase ] ].
		(characters size > 1 and: [ (self prefixMapOf: characters) notNil ]) ifTrue: [
			| map |
			map := self prefixMapOf: characters.
			^ ignoreCase
				  ifTrue: [
					  [ :char :matcher |
					  | upper |
					  upper := char asUppercase.
					  upper isCharacter
						  ifTrue: [ upper asInteger < 256 and: [ (map at: upper asInteger + 1) = 1 ] ]
						  ifFalse: [ characters includes: upper ] ] ]
				  ifFalse: [
					  [ :char :matcher |
					  char isCharacter
						  ifTrue: [ char asInteger < 256 and: [ (map at: char asInteger + 1) = 1 ] ]
						  ifFalse: [ characters includes: char ] ] ] ] ].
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
