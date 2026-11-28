Extension { #name : 'RxMatchOptimizer' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatchOptimizer >> prefixLookupTesterOn: characters [
	"The block of Pharo's prefixTester for two or more prefixes, with characters as its p: the same code, which looks the character (its upper case when the case is ignored) up in characters. usePrefixMap puts it in place of Pharo's own block when a prefix is not a Character below 256, so that the next usePrefixMap sees that there is nothing left to replace"

	^ ignoreCase
		  ifTrue: [ [ :char :matcher | characters includes: char asUppercase ] ]
		  ifFalse: [ [ :char :matcher | characters includes: char ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatchOptimizer >> prefixMapOf: characters [
	"A ByteArray of 256 bytes whose byte at the code of a character plus 1 is 1 when the character is one of characters, else 0; or nil when one of characters is not a Character (its class is not Character) of code below 256"

	| map |
	map := ByteArray new: 256.
	characters do: [ :each |
		(each class == Character and: [ each asInteger < 256 ]) ifFalse: [ ^ nil ].
		map at: each asInteger + 1 put: 1 ].
	^ map
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatchOptimizer >> prefixMapTesterOn: characters map: map [
	"A block that answers what the block of Pharo's prefixTester for the prefixes characters (two or more, all Characters below 256, in upper case when the case is ignored) answers: a Character (its upper case when the case is ignored) answers whether the byte of map at its code plus 1 is 1 (false for a code of 256 or more), any other object whether it is in characters, by the same includes: as Pharo's block. An object is a Character here when its class is Character: other objects can answer true to isCharacter (FileReference, DiskDirectoryEntry: a character device) and not understand asInteger. map is the one of prefixMapOf: characters"

	^ ignoreCase
		  ifTrue: [
			  [ :char :matcher |
			  | upper |
			  upper := char asUppercase.
			  upper class == Character
				  ifTrue: [ upper asInteger < 256 and: [ (map at: upper asInteger + 1) = 1 ] ]
				  ifFalse: [ characters includes: upper ] ] ]
		  ifFalse: [
			  [ :char :matcher |
			  char class == Character
				  ifTrue: [ char asInteger < 256 and: [ (map at: char asInteger + 1) = 1 ] ]
				  ifFalse: [ characters includes: char ] ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatchOptimizer >> usePrefixMap [
	"When the test block is the one that Pharo's prefixTester made for two or more prefixes, alone (no other tester: no condition, predicate or excluded character), replace it with the block of prefixMapTesterOn:map:, which looks the characters up in a map of 256 bytes, or, when a prefix is not a Character below 256, with the block of prefixLookupTesterOn:, which is Pharo's. Both answer what Pharo's block answers, and neither is a block of prefixTester, so that a second send changes nothing. The overrides of RxMatcher>>#searchStream: and #proceedSearchingStream: send it once a search has tried 16 positions and has more to try: a matcher that only matches (matches:, matchesRegex:) or searches a few positions keeps Pharo's block, and costs what it costs with Pharo's code. A matcher built before the package was loaded, or while VMPrimitiveOverrides hidden, gets the map at its first such search too"

	| characters map |
	(prefixes size > 1 and: [
		 testBlock notNil and: [
			 testBlock method selector == #prefixTester and: [ testBlock method methodClass == RxMatchOptimizer ] ] ]) ifFalse: [ ^ self ].
	characters := self optimizeSet: prefixes.
	ignoreCase ifTrue: [ characters := characters collect: [ :each | each asUppercase ] ].
	characters size > 1 ifFalse: [ ^ self ].
	map := self prefixMapOf: characters.
	testBlock := map
		             ifNil: [ self prefixLookupTesterOn: characters ]
		             ifNotNil: [ self prefixMapTesterOn: characters map: map ]
]
