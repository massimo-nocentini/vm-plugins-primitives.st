Extension { #name : 'Set' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Set >> presizedReject: rejectBlock thenCollect: collectBlock [
	"Collection>>#reject:thenCollect:, whose answer does not cluster, as presizedSelect:thenCollect: makes it for the elements that rejectBlock does not reject"

	| newCollection limit index stop next capacity value hash previous read identity streak |
	newCollection := self copyEmpty.
	limit := array size.
	index := read := previous := streak := 0.
	identity := self class == IdentitySet.
	next := 64.
	[ index < limit ] whileTrue: [
		stop := index + 64 min: limit.
		index + 1 to: stop do: [ :slotIndex |
			(array at: slotIndex) ifNotNil: [ :slot |
				| each |
				each := slot enclosedElement.
				(rejectBlock value: each) ifFalse: [ value := newCollection add: (collectBlock value: each) ] ] ].
		index := stop.
		newCollection size < next ifFalse: [
			capacity := newCollection capacity.
			hash := (identity
				         ifTrue: [ value identityHash ]
				         ifFalse: [ value hash ]) \\ limit.
			streak := (hash - previous \\ limit - (index - read)) abs < 256
				          ifTrue: [ streak + 1 ]
				          ifFalse: [ 0 ].
			(streak >= 3 and: [ capacity > 256 and: [ index > capacity and: [ newCollection size + 64 > (capacity * 3 // 8) and: [ newCollection size * 8 > (index * 3) ] ] ] ]) ifTrue: [
				VMPrimitiveCollectionOverrides grow: newCollection.
				capacity := newCollection capacity ].
			previous := hash.
			read := index.
			next := capacity * 3 // 8 - 64 ] ].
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
	"Collection>>#select:thenCollect:, whose answer does not cluster: the values of collectBlock for the elements that selectBlock selects, in the order of my slots (as Set>>#do: enumerates them), are added to my copyEmpty as they come, as Pharo's code adds them (of two equal values, 1 and 1.0, the first is kept), and the answer grows as in Pharo's code, to Pharo's capacities, but sooner when its values follow my slots. Values that follow my slots (the elements themselves, or values whose hashes differ from theirs by a constant) home in the answer's slots in the order of mine: once my slots read outnumber its capacity they home a second time where the first ones are, and a table filled to three quarters by two such sweeps holds one cluster that every later value walks (Pharo's capacities double, so mine is close to twice, four times... the answer's: Set>>#select:thenCollect: of 1,000,000 SmallIntegers took more than 60 s, keeping 5 in 6 of them 133 s). Every 64 of my slots, once the answer holds 64 values, it is looked at: when the hash of the last value advanced, modulo my capacity, as my slots read did since the last look (give or take 256), at three looks in a row (values drawn at random do so at one look in 30 or so), and my slots read outnumber its capacity, of more than 256 slots (smaller tables, which Pharo's code grows for few values, cost a few thousand probes at most), and the values are three eighths of my slots read or more (fewer, as a selection of half of my elements gives, cannot fill two sweeps beyond three quarters), it is grown (VMPrimitiveCollectionOverrides class>>#grow:, as HashedCollection>>#grow would) once the next 64 slots could fill three eighths of it: two sweeps then fill none of it beyond three quarters. Values that do not follow my slots home anywhere, and the answer grows as in Pharo's code only, as large. Nothing is estimated or counted per value; the loops are written out, without blocks of their own"

	| newCollection limit index stop next capacity value hash previous read identity streak |
	newCollection := self copyEmpty.
	limit := array size.
	index := read := previous := streak := 0.
	identity := self class == IdentitySet.
	next := 64.
	[ index < limit ] whileTrue: [
		stop := index + 64 min: limit.
		index + 1 to: stop do: [ :slotIndex |
			(array at: slotIndex) ifNotNil: [ :slot |
				| each |
				each := slot enclosedElement.
				(selectBlock value: each) ifTrue: [ value := newCollection add: (collectBlock value: each) ] ] ].
		index := stop.
		newCollection size < next ifFalse: [
			capacity := newCollection capacity.
			hash := (identity
				         ifTrue: [ value identityHash ]
				         ifFalse: [ value hash ]) \\ limit.
			streak := (hash - previous \\ limit - (index - read)) abs < 256
				          ifTrue: [ streak + 1 ]
				          ifFalse: [ 0 ].
			(streak >= 3 and: [ capacity > 256 and: [ index > capacity and: [ newCollection size + 64 > (capacity * 3 // 8) and: [ newCollection size * 8 > (index * 3) ] ] ] ]) ifTrue: [
				VMPrimitiveCollectionOverrides grow: newCollection.
				capacity := newCollection capacity ].
			previous := hash.
			read := index.
			next := capacity * 3 // 8 - 64 ] ].
	^ newCollection
]
