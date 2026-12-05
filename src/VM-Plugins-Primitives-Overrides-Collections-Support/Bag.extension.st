Extension { #name : 'Bag' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizableContents [
	"My contents, the Dictionary of my distinct elements and their numbers of occurrences, whose capacity presizedCollect: sets"

	^ contents
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizeContentsToHold: count [
	"My contents grown at once to the capacity that count distinct elements would grow them to (VMPrimitiveCollectionOverrides class>>#presize:toHold:)"

	VMPrimitiveCollectionOverrides presize: contents toHold: count
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizedCollect: aBlock [
	"Collection>>#collect: with its answer grown once: aBlock is evaluated for each occurrence of each element, in the order of Bag>>#do: (the slots of my contents, each element as many times as it occurs), and its values are added to my copyEmpty as Pharo's code adds them, as they come, in that order (of two equal values, 1 and 1.0, the first is kept, as in Pharo). Once the answer holds threshold distinct values, 4 times the square root of my number of distinct elements and at least 64 (values of which few are distinct never get there; in a table that grows, the walks of linear probing along the clusters of values that Pharo's code may pile there cost at most about threshold squared / 2 probes, 8 per distinct element of mine, in practice a few per value added there; its size, which one value grows by one at most, is read only when values, the number of values made, reaches next), its contents are grown at once to the capacity that as many more distinct values as I have distinct elements left would grow them to (a block that answers equal values for equal elements makes no more), or as many as my elements read so far let expect when fewer, and a quarter more (VMPrimitiveCollectionOverrides class>>#expect:distinctOf:after:), and shrunk once (one rehash) when their capacity is still 8 times what Pharo's code leaves them with (VMPrimitiveCollectionOverrides class>>#fit:from:): at the end, or as soon as 4,096 values brought fewer new distinct ones than an eighth of them (values all distinct at first, then repeated: the values that follow are added faster to the smaller table, which fits in the caches). The loop is written out, over the Array of my contents (that of Dictionary>>#associationsDo:, which reads it once, as here; my contents are a Dictionary or an IdentityDictionary, Bag class>>#contentsClass), without blocks of its own: a block whose temporaries the loop changes cost 2 to 4 % of collect:, natively and in the WebAssembly interpreter"

	| newCollection answer slots remaining threshold values next start distinct |
	newCollection := self copyEmpty.
	answer := newCollection presizableContents.
	slots := contents array.
	remaining := contents size.
	threshold := remaining > 256 ifTrue: [ remaining sqrtFloor * 4 ] ifFalse: [ 64 ].
	values := 0.
	next := threshold.
	1 to: slots size do: [ :index |
		(slots at: index) ifNotNil: [ :assoc |
			| each count |
			each := assoc key.
			count := assoc value.
			1 to: count do: [ :occurrence | newCollection add: (aBlock value: each) ].
			remaining := remaining - 1.
			(values := values + count) < next ifFalse: [
				start
					ifNil: [
						| read expected |
						distinct := answer size.
						distinct < threshold
							ifTrue: [ next := values + threshold - distinct ]
							ifFalse: [
								start := answer capacity.
								next := values + 4096.
								remaining := remaining max: 0.
								read := contents size - remaining max: distinct.
								VMPrimitiveCollectionOverrides
									presize: answer
									toHold: (distinct + remaining min: (expected := VMPrimitiveCollectionOverrides expect: distinct distinctOf: read + remaining after: read) + (expected - distinct // 4) + 1) ] ]
					ifNotNil: [
						answer size - distinct * 8 < (values + 4096 - next) ifTrue: [ VMPrimitiveCollectionOverrides fit: answer from: start ].
						distinct := answer size.
						next := values + 4096 ] ] ] ].
	start ifNotNil: [ VMPrimitiveCollectionOverrides fit: answer from: start ].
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
	newCollection presizeContentsToHold: direct + (fill // 2) + (full ifNil: [ 0 ] ifNotNil: [ full inject: 0 into: [ :sum :each | sum + (each size // 2) ] ]).
	full ifNotNil: [
		full do: [ :each | 1 to: each size by: 2 do: [ :index | newCollection add: (each at: index) withOccurrences: (each at: index + 1) ] ] ].
	1 to: fill by: 2 do: [ :index | newCollection add: (chunk at: index) withOccurrences: (chunk at: index + 1) ].
	^ newCollection
]
