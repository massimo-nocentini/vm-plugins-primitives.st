Extension { #name : 'Set' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Set >> select: aBlock [
	"Not a method of Pharo: Set inherits Collection>>#select: (also behind reject:), which adds to a table that grows from 5 slots and takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (64 to 70 s for 1,000,000 SmallIntegers: VMPrimitiveCollectionOverrides). For exactly a Set or an IdentitySet of 4 elements or more, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedSelect: makes the answer once, of its final size; otherwise the code below, Collection's method (the same in Pharo 12 to 15), runs here, without a send to super (which cost the other classes, PluggableSet, WeakSet, the classes of users, a frame more), after one test of the size, or from 4 elements on the test of the class"

	| newCollection |
	tally < 4 ifFalse: [
		(VMPrimitiveCollectionOverridesActive == true and: [
			 (newCollection := self class) == Set or: [ newCollection == IdentitySet ] ]) ifTrue: [
			^ self presizedSelect: aBlock ] ].
	newCollection := self copyEmpty.
	self do: [ :each | (aBlock value: each) ifTrue: [ newCollection add: each ] ].
	^ newCollection
]
