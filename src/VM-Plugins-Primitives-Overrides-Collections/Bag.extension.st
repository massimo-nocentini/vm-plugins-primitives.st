Extension { #name : 'Bag' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Bag >> select: aBlock [
	"Not a method of Pharo: Bag inherits Collection>>#select: (also behind reject:), which adds to a table that grows from 7 slots (its contents) and takes a time quadratic in my number of distinct elements when the capacity of my contents is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). For exactly a Bag or an IdentityBag of 4 distinct elements or more, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedSelect: makes the answer once, of its final size; otherwise the code below, Collection's method (the same in Pharo 12 to 15), runs here, without a send to super (a frame more for the other classes), after one test of the size, or from 4 distinct elements on the test of the class"

	| newCollection |
	contents size < 4 ifFalse: [
		(VMPrimitiveCollectionOverridesActive == true and: [
			 (newCollection := self class) == Bag or: [ newCollection == IdentityBag ] ]) ifTrue: [
			^ self presizedSelect: aBlock ] ].
	newCollection := self copyEmpty.
	self do: [ :each | (aBlock value: each) ifTrue: [ newCollection add: each ] ].
	^ newCollection
]
