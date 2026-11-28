Extension { #name : 'SortedCollection' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SortedCollection >> reSort [

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): without a sort block (the default, <=: asSortedCollection, as: SortedCollection, addAll:), elements that are numbers or strings are sorted by the TimSortPlugin, in a stable way (where Pharo's quicksort may swap elements that are equal but not identical, such as 1 and 1.0); else, and when the primitive does not take them, Pharo's code below, unchanged, runs"

	(sortBlock isNil and: [
		 lastIndex <= firstIndex or: [
			 VMPrimitiveOverrides sort: array from: firstIndex to: lastIndex ] ]) ifTrue: [
		^ self ].
	self sort: firstIndex to: lastIndex
]
