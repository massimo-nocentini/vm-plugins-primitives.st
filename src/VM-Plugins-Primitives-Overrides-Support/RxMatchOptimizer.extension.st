Extension { #name : 'RxMatchOptimizer' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatchOptimizer >> prefixMapOf: characters [
	"A ByteArray of 256 bytes whose byte at the code of a character plus 1 is 1 when the character is one of characters, else 0; or nil when one of characters is not a Character of code below 256 (the block of prefixMapTesterOn: then keeps looking them up in the prefixes)"

	| map |
	map := ByteArray new: 256.
	characters do: [ :each |
		(each isCharacter and: [ each asInteger < 256 ]) ifFalse: [ ^ nil ].
		map at: each asInteger + 1 put: 1 ].
	^ map
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatchOptimizer >> prefixMapTesterOn: characters [
	"The block that the override of prefixTester answers for characters, the two or more prefixes as Pharo's prefixTester makes them (optimizeSet:, then in upper case when the case is ignored). For its first 15 calls it answers what Pharo's block answers, by the same lookup in characters; at the 16th call it builds the map of prefixMapOf: (nil when a prefix is not a Character below 256: it then keeps looking them up in characters), with which a Character answers whether its code (of its upper case when the case is ignored) is in the map, and any other object is looked up in characters, as in Pharo's block. A matcher built for a single match (matchesRegex:) never builds the map"

	| map calls |
	calls := 0.
	^ ignoreCase
		  ifTrue: [
			  [ :char :matcher |
			  | upper |
			  upper := char asUppercase.
			  map ifNil: [ (calls := calls + 1) = 16 ifTrue: [ map := self prefixMapOf: characters ] ].
			  (map notNil and: [ upper isCharacter ])
				  ifTrue: [ upper asInteger < 256 and: [ (map at: upper asInteger + 1) = 1 ] ]
				  ifFalse: [ characters includes: upper ] ] ]
		  ifFalse: [
			  [ :char :matcher |
			  map ifNil: [ (calls := calls + 1) = 16 ifTrue: [ map := self prefixMapOf: characters ] ].
			  (map notNil and: [ char isCharacter ])
				  ifTrue: [ char asInteger < 256 and: [ (map at: char asInteger + 1) = 1 ] ]
				  ifFalse: [ characters includes: char ] ] ]
]
