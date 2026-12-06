Extension { #name : 'Dictionary' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Dictionary >> presizedAssociationsSelect: aBlock [
	"Dictionary>>#associationsSelect: with its answer grown once: the associations for which aBlock answers true (the same objects), in the order of my slots (those of the Array I had when I began, as Dictionary>>#associationsDo: enumerates them), the first 64 added to my copyEmpty as Pharo's code adds them (such tables take no time to cluster), the others gathered (in Arrays of 4,096 slots at most, allocated in the young space), then added to it after it is grown at once to the capacity they would grow it to (VMPrimitiveCollectionOverrides). The loop is written out, without blocks of its own, so that the temporaries need no context of their own (a selection of no element costs what Pharo's does)"

	| newCollection slots direct full chunk fill |
	newCollection := self copyEmpty.
	slots := array.
	direct := 0.
	1 to: slots size do: [ :index |
		(slots at: index) ifNotNil: [ :each |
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
Dictionary >> presizedCollect: aBlock [
	"Dictionary>>#collect: with its answer (my copyEmpty) grown at once to the capacity that my size grows it to, so that it does not grow on the way: the same keys, in new associations, with the values of aBlock, evaluated in the order of my slots (those of the Array I had when I began, as Dictionary>>#associationsDo: enumerates them; the loop is written out)"

	| newCollection slots |
	newCollection := self copyEmpty.
	VMPrimitiveCollectionOverrides presize: newCollection toHold: tally.
	slots := array.
	1 to: slots size do: [ :index |
		(slots at: index) ifNotNil: [ :each | newCollection at: each key put: (aBlock value: each value) ] ].
	^ newCollection
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Dictionary >> presizedReject: rejectBlock thenCollect: collectBlock from: start to: limit into: newDictionary [
	"Kept for the processes parked in an earlier Dictionary>>#reject:thenCollect: (VMPrimitiveCollectionOverrides: its helpers are never renamed or removed): VMPrimitiveCollectionOverrides class>>#reject:thenCollect:of:from:to:into:, which the override sends now"

	^ VMPrimitiveCollectionOverrides reject: rejectBlock thenCollect: collectBlock of: self from: start to: limit into: newDictionary
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Dictionary >> presizedSelect: aBlock [
	"Dictionary>>#select: with its answer grown once: copies of the associations whose values aBlock selects, made in the order of my slots (those of the Array I had when I began, as Dictionary>>#associationsDo: enumerates them) as aBlock answers true, the first 64 added to my copyEmpty as Pharo's code adds them (such tables take no time to cluster), the others gathered (in Arrays of 4,096 slots at most, allocated in the young space), then added to it after it is grown at once to the capacity they would grow it to (VMPrimitiveCollectionOverrides). The loop is written out, without blocks of its own, so that the temporaries need no context of their own (a selection of no element costs what Pharo's does)"

	| newCollection slots direct full chunk fill |
	newCollection := self copyEmpty.
	slots := array.
	direct := 0.
	1 to: slots size do: [ :index |
		(slots at: index) ifNotNil: [ :each |
			(aBlock value: each value) ifTrue: [
				direct < 64
					ifTrue: [
						newCollection add: each copy.
						direct := direct + 1 ]
					ifFalse: [
						(chunk isNil or: [ fill = chunk size ]) ifTrue: [
							chunk ifNotNil: [ full := VMPrimitiveCollectionOverrides chunks: full with: chunk ].
							chunk := Array new: ((tally min: 4096) max: 16).
							fill := 0 ].
						chunk at: (fill := fill + 1) put: each copy ] ] ] ].
	chunk ifNil: [ ^ newCollection ].
	^ VMPrimitiveCollectionOverrides add: full and: chunk upTo: fill to: newCollection
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Dictionary >> presizedSelect: selectBlock thenCollect: collectBlock from: start to: limit into: newDictionary [
	"Kept for the processes parked in an earlier Dictionary>>#select:thenCollect: (VMPrimitiveCollectionOverrides: its helpers are never renamed or removed): VMPrimitiveCollectionOverrides class>>#select:thenCollect:of:from:to:into:, which the override sends now"

	^ VMPrimitiveCollectionOverrides select: selectBlock thenCollect: collectBlock of: self from: start to: limit into: newDictionary
]
