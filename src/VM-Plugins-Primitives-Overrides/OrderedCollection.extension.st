Extension { #name : 'OrderedCollection' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
OrderedCollection >> sort [
	"Sort this collection into ascending order using the '<=' operator: as SequenceableCollection>>#sort, which sends sort: with a block of <="

	"VM-Plugins-Primitives-Overrides: the elements of an OrderedCollection (not of a subclass: a SortedCollection keeps the block) that are numbers or strings are sorted by the TimSortPlugin, stably as the merge sort of OrderedCollection>>#sort:, so in the same order; else, and when the primitive does not take them, that sort: runs"

	(self class == OrderedCollection and: [
		 self size <= 1 or: [
			 VMPrimitiveOverrides sort: array from: firstIndex to: lastIndex ] ]) ifTrue: [
		^ self ].
	self sort: [ :a :b | a <= b ]
]
