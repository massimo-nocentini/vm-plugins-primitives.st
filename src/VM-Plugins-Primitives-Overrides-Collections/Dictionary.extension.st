Extension { #name : 'Dictionary' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Dictionary >> associationsSelect: aBlock [
	"Evaluate aBlock with each of my associations as the argument. Collect
	into a new dictionary, only those associations for which aBlock evaluates
	to true."

	"Override of Pharo's method (Collections-Unordered): for exactly a Dictionary or an IdentityDictionary of 4 keys or more, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedAssociationsSelect: makes the answer once, of its final size; the code below adds to a table that grows from 5 slots, which takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). Otherwise the code below, unchanged, runs: smaller receivers and the other classes (PluggableDictionary, WeakValueDictionary, the classes of users) pay one test of the size (tally < 4), or, from 4 keys on, the test of the class, before it (testing the class first cost them 5-6 ns a call, 7 % of collect: on an empty PluggableDictionary) (from 4 to 31 keys the test of the class costs a receiver of another class more than 2 % of the cheapest of these enumerations, a selection of no element; the user's decision of 2026-12-06 waives the 2 % rule for these cells, for empty receivers, and leaves receivers with a nil tally unsupported: VMPrimitiveCollectionOverrides)"

	| newCollection answer |
	tally < 4
		ifTrue: [
			answer := self copyEmpty.
			self associationsDo:
				[:each |
				(aBlock value: each) ifTrue: [answer add: each]].
			^answer ]
		ifFalse: [
			(VMPrimitiveCollectionOverridesActive == true and: [
				 (newCollection := self class) == Dictionary or: [ newCollection == IdentityDictionary ] ])
				ifTrue: [ ^ self presizedAssociationsSelect: aBlock ]
				ifFalse: [
					newCollection := self copyEmpty.
					self associationsDo:
						[:each |
						(aBlock value: each) ifTrue: [newCollection add: each]].
					^newCollection ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Dictionary >> collect: aBlock [
	"Evaluate aBlock with each of my values as the argument.  Collect the
	resulting values into a collection that is like me. Answer with the new
	collection."

	"Override of Pharo's method (Collections-Unordered): for exactly a Dictionary or an IdentityDictionary of 4 keys or more, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedCollect: makes the answer sized for my size; the code below adds to a table that grows from 5 slots, which takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (31 s for 1,000,000 SmallIntegers: VMPrimitiveCollectionOverrides). Otherwise the code below, unchanged, runs: smaller receivers and the other classes (PluggableDictionary, WeakValueDictionary, the classes of users) pay one test of the size (tally < 4), or, from 4 keys on, the test of the class, before it (testing the class first cost them 5-6 ns a call, 7 % of collect: on an empty PluggableDictionary) (from 4 to 31 keys the test of the class costs a receiver of another class more than 2 % of the cheapest of these enumerations, a selection of no element; the user's decision of 2026-12-06 waives the 2 % rule for these cells, for empty receivers, and leaves receivers with a nil tally unsupported: VMPrimitiveCollectionOverrides)"

	| newCollection answer |
	tally < 4
		ifTrue: [
			answer := self copyEmpty.
			self associationsDo:[:each |
				answer at: each key put: (aBlock value: each value).
			].
			^answer ]
		ifFalse: [
			(VMPrimitiveCollectionOverridesActive == true and: [
				 (newCollection := self class) == Dictionary or: [ newCollection == IdentityDictionary ] ])
				ifTrue: [ ^ self presizedCollect: aBlock ]
				ifFalse: [
					newCollection := self copyEmpty.
					self associationsDo:[:each |
						newCollection at: each key put: (aBlock value: each value).
					].
					^newCollection ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Dictionary >> reject: rejectBlock thenCollect: collectBlock [
	"Optimized version of Collection>>#reject:thenCollect:"

	"Override of Pharo's method (Collections-Unordered): Pharo's loop adds to a table that grows from 5 slots and takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). For exactly a Dictionary or an IdentityDictionary of more than 73 keys, when the global variable VMPrimitiveCollectionOverridesActive is true, the third loop below is Pharo's, counting the keys it puts: at the 73rd (Pharo's answer grows from 97 slots to 211 at its 74th; handed over at the 64th, selections of 65 to 73 keys cost 2 to 7 % more for no growth saved), VMPrimitiveCollectionOverrides class>>#reject:thenCollect:of:from:to:into: makes the rest (a class-side method: a process parked in the loop while VM-Plugins-Primitives-Overrides-Collections-Support is unloaded still finds it in the obsolete class) (it gathers the associations that at:put: would make, then adds them to the answer grown at once to the capacity they would grow it to). Otherwise the first loop (73 keys or fewer) or the second (the other classes), Pharo's unchanged, runs: smaller receivers, which never get there, pay nothing for the count (in the interpreter of the WebAssembly VM, a test of the count for each key put cost 5 % of select:thenCollect: of 10 keys)"

	| newDictionary limit put assoc |
	tally = 0 ifTrue: [ ^ self copyEmpty ].
	newDictionary := self copyEmpty.
	tally <= 73 ifTrue: [
		1 to: array size do: [ :index |
			assoc := array at: index.
			assoc ifNotNil: [
				(rejectBlock value: assoc value) ifFalse: [
					newDictionary at: assoc key put: (collectBlock value: assoc value) ] ] ].
		^ newDictionary ].
	(VMPrimitiveCollectionOverridesActive == true and: [
		 (limit := self class) == Dictionary or: [ limit == IdentityDictionary ] ]) ifFalse: [
		1 to: array size do: [ :index |
			assoc := array at: index.
			assoc ifNotNil: [
				(rejectBlock value: assoc value) ifFalse: [
					newDictionary at: assoc key put: (collectBlock value: assoc value) ] ] ].
		^ newDictionary ].
	limit := array size.
	put := 0.
	1 to: limit do: [ :index |
		assoc := array at: index.
		assoc ifNotNil: [
			(rejectBlock value: assoc value) ifFalse: [
				newDictionary at: assoc key put: (collectBlock value: assoc value).
				(put := put + 1) = 73 ifTrue: [
					^ VMPrimitiveCollectionOverrides reject: rejectBlock thenCollect: collectBlock of: self from: index + 1 to: limit into: newDictionary ] ] ] ].
	^ newDictionary
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Dictionary >> select: aBlock [

	"Evaluate aBlock with each of my values as the argument. Collect into a new dictionary, only those associations for which aBlock evaluates to true.

	```
	d := Dictionary withAll: #(1 2 3 4 5). ""a Dictionary(1->1 2->2 3->3 4->4 5->5 )""
	d select: [ :each | each even ]. ""a Dictionary(2->2 4->4 )""
	```
	"

	"Override of Pharo's method (Collections-Unordered), also behind reject: (Collection>>#reject:): for exactly a Dictionary or an IdentityDictionary of 4 keys or more, when the global variable VMPrimitiveCollectionOverridesActive is true, presizedSelect: makes the answer once, of its final size; the code below adds to a table that grows from 5 slots, which takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). Otherwise the code below, unchanged, runs: smaller receivers and the other classes (PluggableDictionary, WeakValueDictionary, the classes of users) pay one test of the size (tally < 4), or, from 4 keys on, the test of the class, before it (testing the class first cost them 5-6 ns a call, 7 % of collect: on an empty PluggableDictionary) (from 4 to 31 keys the test of the class costs a receiver of another class more than 2 % of the cheapest of these enumerations, a selection of no element; the user's decision of 2026-12-06 waives the 2 % rule for these cells, for empty receivers, and leaves receivers with a nil tally unsupported: VMPrimitiveCollectionOverrides)"

	| newCollection answer |
	tally < 4
		ifTrue: [
			answer := self copyEmpty.
			self associationsDo: [ :each |
				(aBlock value: each value) ifTrue: [ answer add: each copy ] ].
			^ answer ]
		ifFalse: [
			(VMPrimitiveCollectionOverridesActive == true and: [
				 (newCollection := self class) == Dictionary or: [ newCollection == IdentityDictionary ] ])
				ifTrue: [ ^ self presizedSelect: aBlock ]
				ifFalse: [
					newCollection := self copyEmpty.
					self associationsDo: [ :each |
						(aBlock value: each value) ifTrue: [ newCollection add: each copy ] ].
					^ newCollection ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections' }
Dictionary >> select: selectBlock thenCollect: collectBlock [
	"Optimized version of Collection>>#select:thenCollect:"

	"Override of Pharo's method (Collections-Unordered): Pharo's loop adds to a table that grows from 5 slots and takes a time quadratic in my size when my capacity is close to a multiple of one of its capacities (VMPrimitiveCollectionOverrides). For exactly a Dictionary or an IdentityDictionary of more than 73 keys, when the global variable VMPrimitiveCollectionOverridesActive is true, the third loop below is Pharo's, counting the keys it puts: at the 73rd (Pharo's answer grows from 97 slots to 211 at its 74th; handed over at the 64th, selections of 65 to 73 keys cost 2 to 7 % more for no growth saved), VMPrimitiveCollectionOverrides class>>#select:thenCollect:of:from:to:into: makes the rest (a class-side method: a process parked in the loop while VM-Plugins-Primitives-Overrides-Collections-Support is unloaded still finds it in the obsolete class) (it gathers the associations that at:put: would make, then adds them to the answer grown at once to the capacity they would grow it to). Otherwise the first loop (73 keys or fewer) or the second (the other classes), Pharo's unchanged, runs: smaller receivers, which never get there, pay nothing for the count (in the interpreter of the WebAssembly VM, a test of the count for each key put cost 5 % of select:thenCollect: of 10 keys)"

	| newDictionary limit put assoc |
	tally = 0 ifTrue: [ ^ self copyEmpty ].
	newDictionary := self copyEmpty.
	tally <= 73 ifTrue: [
		1 to: array size do: [ :index |
			assoc := array at: index.
			assoc ifNotNil: [
				(selectBlock value: assoc value) ifTrue: [
					newDictionary at: assoc key put: (collectBlock value: assoc value) ] ] ].
		^ newDictionary ].
	(VMPrimitiveCollectionOverridesActive == true and: [
		 (limit := self class) == Dictionary or: [ limit == IdentityDictionary ] ]) ifFalse: [
		1 to: array size do: [ :index |
			assoc := array at: index.
			assoc ifNotNil: [
				(selectBlock value: assoc value) ifTrue: [
					newDictionary at: assoc key put: (collectBlock value: assoc value) ] ] ].
		^ newDictionary ].
	limit := array size.
	put := 0.
	1 to: limit do: [ :index |
		assoc := array at: index.
		assoc ifNotNil: [
			(selectBlock value: assoc value) ifTrue: [
				newDictionary at: assoc key put: (collectBlock value: assoc value).
				(put := put + 1) = 73 ifTrue: [
					^ VMPrimitiveCollectionOverrides select: selectBlock thenCollect: collectBlock of: self from: index + 1 to: limit into: newDictionary ] ] ] ].
	^ newDictionary
]
