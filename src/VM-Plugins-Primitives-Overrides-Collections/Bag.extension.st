Extension { #name : 'Bag' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Bag >> collect: aBlock [
	"Not a method of Pharo: Bag inherits Collection>>#collect:, which adds the value of aBlock for each occurrence of each element to a table that grows from 7 slots (its contents) and takes a time quadratic in my number of distinct elements when the capacity of my contents is close to a multiple of one of its capacities (11 s for 1,000,000 SmallIntegers, more than 60 s for ByteStrings: VMPrimitiveCollectionOverrides). For exactly a Bag of 16 distinct elements or more whose contents are a Dictionary, or an IdentityBag whose contents are an IdentityDictionary (Bag class>>#contentsClass: the contents of the answer, a copyEmpty, are of that class too; a Bag given other contents with setContents:, an OrderedDictionary or a SmallDictionary, has no Array to read, and an IdentityDictionary in a Bag holds keys that the answer's Dictionary may merge), when the global variable VMPrimitiveCollectionOverridesActive is true, presizedCollect: makes an answer that does not cluster; otherwise the code below, Collection's method (the same in Pharo 12 to 15), runs here, without a send to super, after one test of the size, or from 16 distinct elements on the test of the class (below 16, presizedCollect: cost 2 to 3 % more than Pharo's code in the WebAssembly interpreter, for 10 ByteStrings or ByteSymbols, where the answer grows at most twice)"

	| newCollection answer |
	contents size < 16
		ifTrue: [
			answer := self copyEmpty.
			self do: [ :each | answer add: (aBlock value: each) ].
			^ answer ]
		ifFalse: [
			(VMPrimitiveCollectionOverridesActive == true and: [
				 (newCollection := self class) == Bag
					 ifTrue: [ contents class == Dictionary ]
					 ifFalse: [ newCollection == IdentityBag and: [ contents class == IdentityDictionary ] ] ])
				ifTrue: [ ^ self presizedCollect: aBlock ]
				ifFalse: [
					newCollection := self copyEmpty.
					self do: [ :each | newCollection add: (aBlock value: each) ].
					^ newCollection ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Bag >> select: aBlock [
	"Not a method of Pharo: Bag inherits Collection>>#select: (also behind reject:), which adds to a table that grows from 7 slots (its contents) and takes a time quadratic in my number of distinct elements when the capacity of my contents is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). For exactly a Bag of 4 distinct elements or more whose contents are a Dictionary, or such an IdentityBag whose contents are an IdentityDictionary (the contents of the answer, a copyEmpty, are of that class: a Bag given an IdentityDictionary with setContents: holds equal keys that its answer merges, which the presizing would count apart), when the global variable VMPrimitiveCollectionOverridesActive is true, presizedSelect: makes the answer once, of its final size; otherwise the code below, Collection's method (the same in Pharo 12 to 15), runs here, without a send to super (a frame more for the other classes), after one test of the size, or from 4 distinct elements on the test of the class (from 4 to 31 keys the test of the class costs a receiver of another class more than 2 % of the cheapest of these enumerations, a selection of no element; the user's decision of 2026-12-06 waives the 2 % rule for these cells, for empty receivers, and leaves receivers with a nil tally unsupported: VMPrimitiveCollectionOverrides)"

	| newCollection answer |
	contents size < 4
		ifTrue: [
			answer := self copyEmpty.
			self do: [ :each | (aBlock value: each) ifTrue: [ answer add: each ] ].
			^ answer ]
		ifFalse: [
			(VMPrimitiveCollectionOverridesActive == true and: [
				 (newCollection := self class) == Bag
					 ifTrue: [ contents class == Dictionary ]
					 ifFalse: [ newCollection == IdentityBag and: [ contents class == IdentityDictionary ] ] ])
				ifTrue: [ ^ self presizedSelect: aBlock ]
				ifFalse: [
					newCollection := self copyEmpty.
					self do: [ :each | (aBlock value: each) ifTrue: [ newCollection add: each ] ].
					^ newCollection ] ]
]
