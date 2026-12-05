Extension { #name : 'Bag' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Bag >> select: aBlock [
	"Not a method of Pharo: Bag inherits Collection>>#select: (also behind reject:), which adds to a table that grows from 7 slots (its contents) and takes a time quadratic in my number of distinct elements when the capacity of my contents is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). For exactly a Bag or an IdentityBag, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedSelect: makes the answer once, of its final size; otherwise Collection's method runs"

	| kind |
	(VMPrimitiveCollectionOverridesActive == true and: [
		 (kind := self class) == Bag or: [ kind == IdentityBag ] ]) ifTrue: [ ^ self presizedSelect: aBlock ].
	^ super select: aBlock
]
