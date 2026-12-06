Extension { #name : 'Set' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Set >> reject: rejectBlock thenCollect: collectBlock [
	"Not a method of Pharo: Set inherits Collection>>#reject:thenCollect:, which adds the values of collectBlock to a table that grows from 5 slots and takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). For exactly a Set or an IdentitySet of 4 elements or more, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedReject:thenCollect: makes an answer that does not cluster; otherwise the code below, Collection's method (the same in Pharo 12 to 15), runs here, without a send to super, after one test of the size, or from 4 elements on the test of the class (from 4 to 31 keys the test of the class costs a receiver of another class more than 2 % of the cheapest of these enumerations, a selection of no element; the user's decision of 2026-12-06 waives the 2 % rule for these cells, for empty receivers, and leaves receivers with a nil tally unsupported: VMPrimitiveCollectionOverrides)"

	| newCollection answer |
	tally < 4
		ifTrue: [
			answer := self copyEmpty.
			self do: [ :e | (rejectBlock value: e) ifFalse: [ answer add: (collectBlock value: e) ] ].
			^ answer ]
		ifFalse: [
			(VMPrimitiveCollectionOverridesActive == true and: [
				 (newCollection := self class) == Set or: [ newCollection == IdentitySet ] ])
				ifTrue: [ ^ self presizedReject: rejectBlock thenCollect: collectBlock ]
				ifFalse: [
					newCollection := self copyEmpty.
					self do: [ :e | (rejectBlock value: e) ifFalse: [ newCollection add: (collectBlock value: e) ] ].
					^ newCollection ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Set >> select: aBlock [
	"Not a method of Pharo: Set inherits Collection>>#select: (also behind reject:), which adds to a table that grows from 5 slots and takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (64 to 70 s for 1,000,000 SmallIntegers: VMPrimitiveCollectionOverrides). For exactly a Set or an IdentitySet of 4 elements or more, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedSelect: makes the answer once, of its final size; otherwise the code below, Collection's method (the same in Pharo 12 to 15), runs here, without a send to super (which cost the other classes, PluggableSet, WeakSet, the classes of users, a frame more), after one test of the size, or from 4 elements on the test of the class (from 4 to 31 keys the test of the class costs a receiver of another class more than 2 % of the cheapest of these enumerations, a selection of no element; the user's decision of 2026-12-06 waives the 2 % rule for these cells, for empty receivers, and leaves receivers with a nil tally unsupported: VMPrimitiveCollectionOverrides)"

	| newCollection answer |
	tally < 4
		ifTrue: [
			answer := self copyEmpty.
			self do: [ :each | (aBlock value: each) ifTrue: [ answer add: each ] ].
			^ answer ]
		ifFalse: [
			(VMPrimitiveCollectionOverridesActive == true and: [
				 (newCollection := self class) == Set or: [ newCollection == IdentitySet ] ])
				ifTrue: [ ^ self presizedSelect: aBlock ]
				ifFalse: [
					newCollection := self copyEmpty.
					self do: [ :each | (aBlock value: each) ifTrue: [ newCollection add: each ] ].
					^ newCollection ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Set >> select: selectBlock thenCollect: collectBlock [
	"Not a method of Pharo: Set inherits Collection>>#select:thenCollect:, which adds the values of collectBlock to a table that grows from 5 slots and takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). For exactly a Set or an IdentitySet of 4 elements or more, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedSelect:thenCollect: makes an answer that does not cluster; otherwise the code below, Collection's method (the same in Pharo 12 to 15), runs here, without a send to super, after one test of the size, or from 4 elements on the test of the class (from 4 to 31 keys the test of the class costs a receiver of another class more than 2 % of the cheapest of these enumerations, a selection of no element; the user's decision of 2026-12-06 waives the 2 % rule for these cells, for empty receivers, and leaves receivers with a nil tally unsupported: VMPrimitiveCollectionOverrides)"

	| newCollection answer |
	tally < 4
		ifTrue: [
			answer := self copyEmpty.
			self do: [ :e | (selectBlock value: e) ifTrue: [ answer add: (collectBlock value: e) ] ].
			^ answer ]
		ifFalse: [
			(VMPrimitiveCollectionOverridesActive == true and: [
				 (newCollection := self class) == Set or: [ newCollection == IdentitySet ] ])
				ifTrue: [ ^ self presizedSelect: selectBlock thenCollect: collectBlock ]
				ifFalse: [
					newCollection := self copyEmpty.
					self do: [ :e | (selectBlock value: e) ifTrue: [ newCollection add: (collectBlock value: e) ] ].
					^ newCollection ] ]
]
