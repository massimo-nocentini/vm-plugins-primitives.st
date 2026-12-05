Extension { #name : 'Set' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Set >> presizedReject: rejectBlock thenCollect: collectBlock [
	"Collection>>#reject:thenCollect: with its answer grown once, as presizedSelect:thenCollect: makes it for the elements that rejectBlock does not reject"

	| newCollection limit index stop threshold start next distinct regrow |
	newCollection := self copyEmpty.
	limit := array size.
	threshold := tally > 256 ifTrue: [ tally sqrtFloor * 4 ] ifFalse: [ 64 ].
	index := 0.
	[ index < limit ] whileTrue: [
		stop := index + 64 min: limit.
		index + 1 to: stop do: [ :slotIndex |
			(array at: slotIndex) ifNotNil: [ :slot |
				| each |
				each := slot enclosedElement.
				(rejectBlock value: each) ifFalse: [ newCollection add: (collectBlock value: each) ] ] ].
		index := stop.
		start
			ifNil: [
				newCollection size < threshold ifFalse: [
					start := newCollection capacity.
					distinct := newCollection size.
					next := index + 4096.
					VMPrimitiveCollectionOverrides grow: newCollection after: tally * index // limit of: index in: limit.
					regrow := newCollection capacity * 3 // 5 max: newCollection size + 4096 ] ]
			ifNotNil: [
				newCollection size > regrow ifTrue: [
					VMPrimitiveCollectionOverrides grow: newCollection after: tally * index // limit of: index in: limit.
					regrow := newCollection capacity * 3 // 5 max: newCollection size + 4096 ].
				index < next ifFalse: [
					newCollection size - distinct * 8 < (tally * 4096 // limit) ifTrue: [
						VMPrimitiveCollectionOverrides fit: newCollection from: start.
						regrow := newCollection capacity * 3 // 5 max: newCollection size + 4096 ].
					distinct := newCollection size.
					next := index + 4096 ] ] ].
	start ifNotNil: [ VMPrimitiveCollectionOverrides fit: newCollection from: start ].
	^ newCollection
]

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

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Set >> presizedSelect: selectBlock thenCollect: collectBlock [
	"Collection>>#select:thenCollect: with its answer grown once: the values of collectBlock for the elements that selectBlock selects, in the order of my slots (as Set>>#do: enumerates them), are added to my copyEmpty as they come, as Pharo's code adds them (of two equal values, 1 and 1.0, the first is kept). Every 64 of my slots (not after each value: that cost 8 % of the loop in the WebAssembly interpreter) the answer is looked at. While it holds fewer than threshold values, 4 times the square root of my size and at least 64, it grows as in Pharo's code (values of which few are distinct never leave it; in a table that grows, the walks of linear probing along the clusters of values that Pharo's code may pile there cost at most about threshold squared / 2 probes, 8 per element of mine, in practice a few per value added there). From threshold on it is grown at once for the distinct values to expect from my slots left, and a quarter more of those it does not hold yet (VMPrimitiveCollectionOverrides class>>#grow:after:of:in:: as many as the coupon collector's estimate expects from my elements read so far, taken as draws, in proportion to my slots read; values as distinct as their elements, those that cluster in Pharo's code, are expected all distinct, and a selection of few elements lets expect few values; nothing counts the values, which cost 2 to 3 % in the WebAssembly interpreter), and again when it is three fifths full and holds 4,096 more values than when it was last grown or shrunk (the estimate is not made more often); every 4,096 slots whose elements brought fewer new distinct values than an eighth of them, and at the end, it is shrunk once (one rehash) when its capacity is still 8 times what Pharo's code leaves it with (VMPrimitiveCollectionOverrides class>>#fit:from:: values all distinct at first, then repeated, are added faster to the smaller table, which fits in the caches). Nothing is gathered. The loops are written out, without blocks of their own"

	| newCollection limit index stop threshold start next distinct regrow |
	newCollection := self copyEmpty.
	limit := array size.
	threshold := tally > 256 ifTrue: [ tally sqrtFloor * 4 ] ifFalse: [ 64 ].
	index := 0.
	[ index < limit ] whileTrue: [
		stop := index + 64 min: limit.
		index + 1 to: stop do: [ :slotIndex |
			(array at: slotIndex) ifNotNil: [ :slot |
				| each |
				each := slot enclosedElement.
				(selectBlock value: each) ifTrue: [ newCollection add: (collectBlock value: each) ] ] ].
		index := stop.
		start
			ifNil: [
				newCollection size < threshold ifFalse: [
					start := newCollection capacity.
					distinct := newCollection size.
					next := index + 4096.
					VMPrimitiveCollectionOverrides grow: newCollection after: tally * index // limit of: index in: limit.
					regrow := newCollection capacity * 3 // 5 max: newCollection size + 4096 ] ]
			ifNotNil: [
				newCollection size > regrow ifTrue: [
					VMPrimitiveCollectionOverrides grow: newCollection after: tally * index // limit of: index in: limit.
					regrow := newCollection capacity * 3 // 5 max: newCollection size + 4096 ].
				index < next ifFalse: [
					newCollection size - distinct * 8 < (tally * 4096 // limit) ifTrue: [
						VMPrimitiveCollectionOverrides fit: newCollection from: start.
						regrow := newCollection capacity * 3 // 5 max: newCollection size + 4096 ].
					distinct := newCollection size.
					next := index + 4096 ] ] ].
	start ifNotNil: [ VMPrimitiveCollectionOverrides fit: newCollection from: start ].
	^ newCollection
]
