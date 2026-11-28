Extension { #name : 'OrderedCollection' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
OrderedCollection >> implementorsOf: aSelector checks: checks [
	"What self select: [ :class | class includesSelector: aSelector ] thenCollect: [ :class | class >> aSelector ] answers (SystemNavigation>>#allImplementorsOf:, through VMPrimitiveOverrides class>>#implementorsOf:in:checks:), sending the elements the same messages in the same order as OrderedCollection>>#select:thenCollect: does, one element after the other: the primitive selects the elements up to the first one it does not read, which is asked includesSelector: (and then >>), and is called again for the elements after it, read from the array as they are then. The elements it selects are sent only >>, whose lookups it checked to reach Pharo's methods; when it answers nil or 0, the loop of select:thenCollect: goes on for the elements left"

	| newCollection stop index answer element |
	newCollection := self speciesForTransform new.
	stop := lastIndex.
	index := firstIndex.
	[ index <= stop ] whileTrue: [
		answer := VMPrimitiveOverrides primImplementorsOf: aSelector in: array from: index to: stop checks: checks.
		answer class == Array
			ifTrue: [
				index := stop + 1.
				answer do: [ :each |
					each class == SmallInteger
						ifTrue: [
							element := array at: each.
							(element includesSelector: aSelector) ifTrue: [ newCollection addLast: element >> aSelector ].
							index := each + 1 ]
						ifFalse: [ newCollection addLast: each >> aSelector ] ] ]
			ifFalse: [
				answer == 0 ifTrue: [ VMPrimitiveOverrides lookupFailed: checks ].
				index to: stop do: [ :each |
					element := array at: each.
					(element includesSelector: aSelector) ifTrue: [ newCollection addLast: element >> aSelector ] ].
				^ newCollection ] ].
	^ newCollection
]
