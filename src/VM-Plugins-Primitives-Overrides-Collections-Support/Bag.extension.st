Extension { #name : 'Bag' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizableContents [
	"My contents, the Dictionary of my distinct elements and their numbers of occurrences (kept for the processes parked in an earlier presizedCollect:; VMPrimitiveCollectionOverrides class>>#contentsOf: now)"

	^ contents
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizeContentsToHold: count [
	"My contents grown at once to the capacity that count distinct elements would grow them to (kept for the processes parked in an earlier presizedSelect:; VMPrimitiveCollectionOverrides class>>#presizeContentsOf:toHold: now)"

	VMPrimitiveCollectionOverrides presize: contents toHold: count
]


{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizedCollect: aBlock [
	"Collection>>#collect:, whose answer does not cluster: aBlock is evaluated for each occurrence of each element, in the order of Bag>>#do: (the slots of my contents, each element as many times as it occurs), and its values are added to my copyEmpty as Pharo's code adds them, as they come, in that order (of two equal values, 1 and 1.0, the first is kept). The answer's contents grow as in Pharo's code, and sooner when they cluster (see Set>>#presizedSelect:thenCollect:): looked at each time 256 values or more were added and a new one among them (64 while the runs are longer than a quarter of the limit), once they have 512 slots, they are grown when the run of occupied slots from the home of the last value is longer than a sixteenth of their capacity, 256 slots at most (VMPrimitiveCollectionOverrides class>>#clusterOf:at:, #clusterLimitOf:) and my occurrences left in the slots the loop reads may still grow them (may:outgrow:, occurrencesIn:from:; once they cannot, the looks stop), and fitted to Pharo's capacity at the end (fit:from:). My contents are a Dictionary or an IdentityDictionary (Bag>>#collect: checks), whose Array the loop reads once, as Dictionary>>#associationsDo: does; the loop is written out, without blocks of its own"

	| newCollection answer initial slots values value size grown step run limit settled |
	newCollection := self copyEmpty.
	answer := VMPrimitiveCollectionOverrides contentsOf: newCollection.
	initial := answer capacity.
	slots := contents array.
	values := size := 0.
	step := 256.
	grown := settled := false.
	1 to: slots size do: [ :index |
		(slots at: index) ifNotNil: [ :assoc |
			| each count |
			each := assoc key.
			count := assoc value.
			1 to: count do: [ :occurrence | value := newCollection add: (aBlock value: each) ].
			(values := values + count) < step ifFalse: [
				values := 0.
				(answer size > size and: [ answer capacity >= 512 and: [ settled not ] ]) ifTrue: [
					run := VMPrimitiveCollectionOverrides clusterOf: answer at: value.
					limit := VMPrimitiveCollectionOverrides clusterLimitOf: answer.
					step := run * 4 > limit
						        ifTrue: [ 64 ]
						        ifFalse: [ 256 ].
					run > limit ifTrue: [
						(VMPrimitiveCollectionOverrides may: answer outgrow: (VMPrimitiveCollectionOverrides occurrencesIn: slots from: index + 1))
							ifTrue: [
								VMPrimitiveCollectionOverrides grow: answer.
								grown := true.
								step := 256 ]
							ifFalse: [
								"the answer's size plus my occurrences left in slots never grows: it can no longer grow, and no look is needed any more"
								settled := true.
								step := 256 ] ] ].
				size := answer size ] ] ].
	grown ifTrue: [ VMPrimitiveCollectionOverrides fit: answer from: initial ].
	^ newCollection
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
	VMPrimitiveCollectionOverrides presizeContentsOf: newCollection toHold: direct + (fill // 2) + (full ifNil: [ 0 ] ifNotNil: [ full inject: 0 into: [ :sum :each | sum + (each size // 2) ] ]).
	full ifNotNil: [
		full do: [ :each | 1 to: each size by: 2 do: [ :index | newCollection add: (each at: index) withOccurrences: (each at: index + 1) ] ] ].
	1 to: fill by: 2 do: [ :index | newCollection add: (chunk at: index) withOccurrences: (chunk at: index + 1) ].
	^ newCollection
]
