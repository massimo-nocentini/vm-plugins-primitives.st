Extension { #name : 'Set' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Set >> select: aBlock [
	"Not a method of Pharo: Set inherits Collection>>#select: (also behind reject:), which adds to a table that grows from 5 slots and takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (64 to 70 s for 1,000,000 SmallIntegers: VMPrimitiveCollectionOverrides). For exactly a Set or an IdentitySet, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedSelect: makes the answer once, of its final size; otherwise Collection's method runs"

	| kind |
	(VMPrimitiveCollectionOverridesActive == true and: [
		 (kind := self class) == Set or: [ kind == IdentitySet ] ]) ifTrue: [ ^ self presizedSelect: aBlock ].
	^ super select: aBlock
]
