Extension { #name : 'Set' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Set >> presizedSelect: aBlock [
	"Collection>>#select: with its answer grown once: the elements that aBlock selects, in the order of my slots (as Set>>#do: enumerates them), the first 64 added to my copyEmpty as Pharo's code adds them (such tables take no time to cluster), the others gathered (in Arrays of 4,096 slots at most, allocated in the young space), then added to it after it is grown at once to the capacity they would grow it to (VMPrimitiveCollectionOverrides). The loop is written out, without blocks of its own, so that the temporaries need no context of their own (a selection of no element costs what Pharo's does)"

	| newCollection direct full chunk fill |
	newCollection := self copyEmpty.
	tally = 0 ifTrue: [ ^ newCollection ].
	direct := 0.
	1 to: array size do: [ :index |
		(array at: index) ifNotNil: [ :slot |
			| each |
			each := slot enclosedElement.
			(aBlock value: each) ifTrue: [
				direct < 64
					ifTrue: [
						newCollection add: each.
						direct := direct + 1 ]
					ifFalse: [
						(chunk isNil or: [ fill = chunk size ]) ifTrue: [
							chunk ifNotNil: [ full := VMPrimitiveCollectionOverrides chunks: full with: chunk ].
							chunk := Array new: ((tally min: 4096) max: 16).
							fill := 0 ].
						chunk at: (fill := fill + 1) put: each ] ] ] ].
	chunk ifNil: [ ^ newCollection ].
	^ VMPrimitiveCollectionOverrides add: full and: chunk upTo: fill to: newCollection
]
