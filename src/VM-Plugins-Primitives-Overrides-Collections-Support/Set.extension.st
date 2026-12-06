Extension { #name : 'Set' }


{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Set >> presizedReject: rejectBlock thenCollect: collectBlock [
	"Collection>>#reject:thenCollect:, whose answer does not cluster, as presizedSelect:thenCollect: makes it for the elements that rejectBlock does not reject"

	| newCollection initial slotsLimit index stop step value size grown run limit settled |
	newCollection := self copyEmpty.
	initial := newCollection capacity.
	slotsLimit := array size.
	index := 0.
	step := 256.
	grown := false.
	[ index < slotsLimit ] whileTrue: [
		stop := index + step min: slotsLimit.
		size := newCollection size.
		index + 1 to: stop do: [ :slotIndex |
			(array at: slotIndex) ifNotNil: [ :slot |
				| each |
				each := slot enclosedElement.
				(rejectBlock value: each) ifFalse: [ value := newCollection add: (collectBlock value: each) ] ] ].
		index := stop.
		(newCollection size > size and: [ newCollection capacity >= 512 and: [ settled ~~ array ] ]) ifTrue: [
			run := VMPrimitiveCollectionOverrides clusterOf: newCollection at: value.
			limit := VMPrimitiveCollectionOverrides clusterLimitOf: newCollection.
			step := run * 4 > limit
				        ifTrue: [ 64 ]
				        ifFalse: [ 256 ].
			run > limit ifTrue: [
				(VMPrimitiveCollectionOverrides may: newCollection outgrow: (VMPrimitiveCollectionOverrides elementsOf: self from: index + 1))
					ifTrue: [
						VMPrimitiveCollectionOverrides grow: newCollection.
						grown := true.
						step := 256 ]
					ifFalse: [
						"its size plus my elements left never grows while my slots stay the same Array: the answer can no longer grow, and no look is needed until a block grows me"
						settled := array.
						step := 256 ] ] ] ].
	grown ifTrue: [ VMPrimitiveCollectionOverrides fit: newCollection from: initial ].
	^ newCollection
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Set >> presizedSelect: aBlock [
	"Collection>>#select: with its answer grown once: the elements that aBlock selects, in the order of my slots (as Set>>#do: enumerates them), the first 64 added to my copyEmpty as Pharo's code adds them (such tables take no time to cluster), the others gathered (in Arrays of 4,096 slots at most, allocated in the young space), then added to it after it is grown at once to the capacity they would grow it to (VMPrimitiveCollectionOverrides), unless aBlock grew me meanwhile (then added as Pharo's code adds them, so that the answer is as large as Pharo's). The loop is written out, without blocks of its own, so that the temporaries need no context of their own (a selection of no element costs what Pharo's does)"

	| newCollection slots direct full chunk fill |
	newCollection := self copyEmpty.
	slots := array.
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
	"aBlock grew me (my array is another one): the loop, as Set>>#do:, read the slots of the new array from where it was, and may have gathered an element twice; it is added once, without growing the answer for the gathered count first"
	array == slots ifFalse: [ ^ VMPrimitiveCollectionOverrides addUnsized: full and: chunk upTo: fill to: newCollection ].
	^ VMPrimitiveCollectionOverrides add: full and: chunk upTo: fill to: newCollection
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Set >> presizedSelect: selectBlock thenCollect: collectBlock [
	"Collection>>#select:thenCollect:, whose answer does not cluster: the values of collectBlock for the elements that selectBlock selects, in the order of my slots (as Set>>#do: enumerates them), are added to my copyEmpty as they come, as Pharo's code adds them (of two equal values, 1 and 1.0, the first is kept), and the answer grows as in Pharo's code, and sooner when it clusters: every 256 of my slots that added a value (every 64 while the runs are longer than a quarter of the limit below), in an answer of 512 slots or more, the run of occupied slots from the home of the last value added is walked (VMPrimitiveCollectionOverrides class>>#clusterOf:at:), and when it is longer than a sixteenth of the answer's capacity (256 slots at most, clusterLimitOf:) and my elements left may still grow the answer (may:outgrow:, elementsOf:from:), the answer is grown at once (grow:), as HashedCollection>>#grow would; once they cannot (the answer's size plus my elements left never grows while my slots stay the same Array), the looks stop, so that the slots left are counted once more at most. Values whose homes follow my slots (the elements, x negated, x + k, x * 2...) sweep the smaller tables that Pharo's code grows the answer through two times and more (Pharo's capacities double: mine is close to twice, four times... theirs), and every later value walks the cluster that two sweeps leave: Set>>#select:thenCollect: of 1,000,000 SmallIntegers took 125 s, x negated 124 s, keeping 5 in 6 of them 133 s. An answer grown so is fitted to Pharo's capacity for its size at the end (fit:from:), so that it is as large as Pharo's. The loops are written out, without blocks of their own"

	| newCollection initial slotsLimit index stop step value size grown run limit settled |
	newCollection := self copyEmpty.
	initial := newCollection capacity.
	slotsLimit := array size.
	index := 0.
	step := 256.
	grown := false.
	[ index < slotsLimit ] whileTrue: [
		stop := index + step min: slotsLimit.
		size := newCollection size.
		index + 1 to: stop do: [ :slotIndex |
			(array at: slotIndex) ifNotNil: [ :slot |
				| each |
				each := slot enclosedElement.
				(selectBlock value: each) ifTrue: [ value := newCollection add: (collectBlock value: each) ] ] ].
		index := stop.
		(newCollection size > size and: [ newCollection capacity >= 512 and: [ settled ~~ array ] ]) ifTrue: [
			run := VMPrimitiveCollectionOverrides clusterOf: newCollection at: value.
			limit := VMPrimitiveCollectionOverrides clusterLimitOf: newCollection.
			step := run * 4 > limit
				        ifTrue: [ 64 ]
				        ifFalse: [ 256 ].
			run > limit ifTrue: [
				(VMPrimitiveCollectionOverrides may: newCollection outgrow: (VMPrimitiveCollectionOverrides elementsOf: self from: index + 1))
					ifTrue: [
						VMPrimitiveCollectionOverrides grow: newCollection.
						grown := true.
						step := 256 ]
					ifFalse: [
						"its size plus my elements left never grows while my slots stay the same Array: the answer can no longer grow, and no look is needed until a block grows me"
						settled := array.
						step := 256 ] ] ] ].
	grown ifTrue: [ VMPrimitiveCollectionOverrides fit: newCollection from: initial ].
	^ newCollection
]
