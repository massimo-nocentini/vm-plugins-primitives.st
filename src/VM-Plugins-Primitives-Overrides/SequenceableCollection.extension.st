Extension { #name : 'SequenceableCollection' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SequenceableCollection >> sort [
	"Sort this collection into ascending order using the '<=' operator."
	"{8. 5. 3. 9} sort >>> #(3 5 8 9)"
	"{#a. #b. #z. #d} sort >>> #(a b d z)"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): an Array of numbers or of strings is sorted by the TimSortPlugin, stably as Pharo's merge sort, so in the same order; else, and when the primitive does not take the elements, Pharo's code below, unchanged, runs"

	(self class == Array and: [
		 VMPrimitiveOverrides sort: self from: 1 to: self size ]) ifTrue: [ ^ self ].
	self sort: [:a :b | a <= b]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
SequenceableCollection >> sorted [
	"Return a new sequenceable collection which contains the same elements as self but its
elements are sorted in ascending order using the #'<=' operator."
	"#(8 5 3 9) sorted >>> #(3 5 8 9)"
	"#(a b z d) sorted >>> #(a b d z)"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): a copy of an Array or of an OrderedCollection is sorted by #sort, which uses the TimSortPlugin (the copy that sorted: makes, sorted in the same order); else Pharo's code below, unchanged, runs"

	(self class == Array or: [ self class == OrderedCollection ]) ifTrue: [ ^ self copy sort ].
	^self sorted: [ :a :b| a <= b ]
]
