Extension { #name : 'Bag' }

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizableContents [
	"My contents, the Dictionary of my distinct elements and their numbers of occurrences, whose capacity presizedCollect: sets"

	^ contents
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizeContentsToHold: count [
	"My contents grown at once to the capacity that count distinct elements would grow them to (VMPrimitiveCollectionOverrides class>>#presize:toHold:), for presizedSelect:"

	VMPrimitiveCollectionOverrides presize: contents toHold: count
]

{ #category : '*VM-Plugins-Primitives-Overrides-Collections-Support' }
Bag >> presizedCollect: aBlock [
	"Collection>>#collect:, whose answer does not cluster: aBlock is evaluated for each occurrence of each element, in the order of Bag>>#do: (the slots of my contents, each element as many times as it occurs), and its values are added to my copyEmpty as Pharo's code adds them, as they come, in that order (of two equal values, 1 and 1.0, the first is kept). The answer's contents grow as in Pharo's code, to Pharo's capacities, but sooner when the values follow the slots of my contents (see Set>>#presizedSelect:thenCollect:): looked at each time 64 values or more were added, once they hold 64 values, they are grown (VMPrimitiveCollectionOverrides class>>#grow:) when the hash of the last value advanced as the slots of my contents read did, at three looks in a row, those slots outnumber their capacity, of more than 256 slots, and the values held are three eighths of them or more, and the next 64 values could fill three eighths of them. My contents are a Dictionary or an IdentityDictionary (Bag>>#collect: checks), whose Array the loop reads once, as Dictionary>>#associationsDo: does; the loop is written out, without blocks of its own"

	| newCollection answer slots limit next values capacity value hash previous read identity streak |
	newCollection := self copyEmpty.
	answer := newCollection presizableContents.
	slots := contents array.
	limit := slots size.
	next := 64.
	values := previous := read := streak := 0.
	identity := contents class == IdentityDictionary.
	1 to: limit do: [ :index |
		(slots at: index) ifNotNil: [ :assoc |
			| each count |
			each := assoc key.
			count := assoc value.
			1 to: count do: [ :occurrence | value := newCollection add: (aBlock value: each) ].
			(values := values + count) < 64 ifFalse: [
				values := 0.
				answer size < next ifFalse: [
					capacity := answer capacity.
					hash := (identity
						         ifTrue: [ value identityHash ]
						         ifFalse: [ value hash ]) \\ limit.
					streak := (hash - previous \\ limit - (index - read)) abs < 256
						          ifTrue: [ streak + 1 ]
						          ifFalse: [ 0 ].
					(streak >= 3 and: [ capacity > 256 and: [ index > capacity and: [ answer size + 64 > (capacity * 3 // 8) and: [ answer size * 8 > (index * 3) ] ] ] ]) ifTrue: [
						VMPrimitiveCollectionOverrides grow: answer.
						capacity := answer capacity ].
					previous := hash.
					read := index.
					next := capacity * 3 // 8 - 64 ] ] ] ].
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
