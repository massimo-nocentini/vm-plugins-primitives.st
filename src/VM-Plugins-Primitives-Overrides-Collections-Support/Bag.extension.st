Extension { #name : 'Bag' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizeContentsToHold: count [
	"My contents grown at once to the capacity that count distinct elements would grow them to (VMPrimitiveCollectionOverrides class>>#presize:toHold:)"

	VMPrimitiveCollectionOverrides presize: contents toHold: count
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizedSelect: aBlock [
	"Collection>>#select: with its answer grown once. aBlock is evaluated for each occurrence of each element, in the order of Bag>>#do: (the slots of my contents, each element as many times as it occurs); each element it selects at least once is added (add:withOccurrences:) as many times as it selected it, the first 64 to my copyEmpty as Pharo's code adds them (such tables take no time to cluster), the others gathered with their numbers (in Arrays of 4,096 slots at most, allocated in the young space), then added to it after its contents are grown at once to the capacity they would grow them to (VMPrimitiveCollectionOverrides)"

	| newCollection direct full chunk fill |
	newCollection := self copyEmpty.
	direct := 0.
	contents associationsDo: [ :assoc |
		| kept |
		kept := 0.
		assoc value timesRepeat: [ (aBlock value: assoc key) ifTrue: [ kept := kept + 1 ] ].
		kept = 0 ifFalse: [
			direct < 64
				ifTrue: [
					newCollection add: assoc key withOccurrences: kept.
					direct := direct + 1 ]
				ifFalse: [
					(chunk isNil or: [ fill = chunk size ]) ifTrue: [
						chunk ifNotNil: [ full := VMPrimitiveCollectionOverrides chunks: full with: chunk ].
						chunk := Array new: ((contents size * 2 min: 4096) max: 16).
						fill := 0 ].
					chunk
						at: fill + 1 put: assoc key;
						at: (fill := fill + 2) put: kept ] ] ].
	chunk ifNil: [ ^ newCollection ].
	newCollection presizeContentsToHold: direct + (fill // 2) + (full ifNil: [ 0 ] ifNotNil: [ full inject: 0 into: [ :sum :each | sum + (each size // 2) ] ]).
	full ifNotNil: [
		full do: [ :each | 1 to: each size by: 2 do: [ :index | newCollection add: (each at: index) withOccurrences: (each at: index + 1) ] ] ].
	1 to: fill by: 2 do: [ :index | newCollection add: (chunk at: index) withOccurrences: (chunk at: index + 1) ].
	^ newCollection
]
