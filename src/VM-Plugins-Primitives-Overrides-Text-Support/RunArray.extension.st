Extension { #name : 'RunArray' }

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> cacheHoldsRunAt: size [
	"Whether my lastRun and lastOffset are those that at:setRunOffsetAndValue: finds for lastIndex, a SmallInteger not above size (copyReplaceRunsFrom:to:with: sends me for start = 1 when lastIndex is at most stop + 1, and stop is below size), from my first run (my runs being SmallIntegers not below 0 that add up to size): then it finds from them what it finds from my first run, for every index from lastIndex on. My cache is left as it was"

	| index run offset |
	index := lastIndex.
	run := lastRun.
	offset := lastOffset.
	index < 1 ifTrue: [ ^ run == 1 and: [ offset == (index - 1) ] ].
	self loadCacheAt: index size: size from: nil sum: nil.
	^ (lastRun == run and: [ lastOffset == offset ])
		  ifTrue: [ true ]
		  ifFalse: [
			  lastRun := run.
			  lastOffset := offset.
			  false ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> cacheHoldsFirstRun [
	"Whether at:setRunOffsetAndValue: finds for lastIndex, a SmallInteger not above 1, from my lastRun and lastOffset what it finds from my first run, when my runs are SmallIntegers not below 0 (my caller checks that after me): for lastIndex below 1, lastRun must be my first run and lastOffset lastIndex - 1; for 1, lastOffset must be 0 and the runs before lastRun 0 (from lastRun it then passes the runs of 0 that follow, as it does from my first run). It sends no message to my runs, and no sum of them is needed"

	| run |
	lastIndex < 1 ifTrue: [ ^ lastRun == 1 and: [ lastOffset == (lastIndex - 1) ] ].
	(lastOffset == 0 and: [ lastRun class == SmallInteger and: [ lastRun >= 1 and: [ lastRun <= runs size ] ] ]) ifFalse: [ ^ false ].
	run := 1.
	[ run < lastRun ] whileTrue: [
		(runs at: run) == 0 ifFalse: [ ^ false ].
		run := run + 1 ].
	^ true
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> copyReplaceRunsFrom: start to: stop with: replacement [
	"The answer of the code of RunArray>>#copyReplaceFrom:to:with:, (self copyFrom: 1 to: start - 1) , replacement , (self copyFrom: stop + 1 to: self size), made at once from my runs and those of replacement; or nil, when that code must run.
	The answer is a new RunArray with the runs and the values of that code's (the values are the same objects), and its cache empty, as that code's. My lastIndex, lastRun and lastOffset end as that code's at:setRunOffsetAndValue: leaves them: at my size when stop is below it, else at start - 1, and before each comparison of two values they are as they are there before it. The values compared with ~= are those that the two concatenations compare, in their order, and their answers are taken as ifTrue: takes them. Nothing is answered or done before the checks below, which send no message to my runs or values.
	It is made when I and replacement are RunArrays (not of a subclass) holding Arrays of the same size as their runs, replacement is not me, I am not read-only (that code's at:setRunOffsetAndValue: writes my cache), and 1 <= start <= stop + 1. Then:
	- start = 1. (self copyFrom: 1 to: 0) , replacement makes a copy of replacement and touches nothing of mine, so self size, the first thing that code sends to me, is sent first here (not when I have no runs: it sends nothing then, and answers 0). When it answers a SmallInteger that stop reaches (the whole copy, as Text>>#addAttribute: makes), that code answers a copy of replacement (its cache included), or a RunArray without runs and with its cache empty when replacement has no runs, without touching my cache: so here. Else, when the conditions of the next case hold, the copy is made here; when they do not, that code runs here with this size (it compares stop + 1 with it, as its copyFrom:to: does), so that self size is sent once.
	- start > 1, or start = 1 and stop below my size: I have runs, every run of mine is a SmallInteger not below 0 and so is their sum (naturalSize; for start = 1, where self size gave the sum, hasNaturalRuns, which only checks them), start - 1 <= my size, the first run of replacement is a SmallInteger (that code adds it to a run of mine when the values at the first join are equal, and fails there, before the second comparison, when it cannot; the last run of replacement it adds after the second comparison, as the copy here does, to the same run), and the first at:setRunOffsetAndValue: of that code ignores my cache (lastIndex nil, or a SmallInteger after 1, or after stop + 1 for start = 1) or the cache holds the run and offset of lastIndex (cacheHoldsFirstRun for start > 1, checked before my runs are added, so that a cache that does not hold costs nothing more; cacheHoldsRunAt: for start = 1). The runs that at:setRunOffsetAndValue: finds, the first one whose end reaches the index, are found by loadCacheAt:size:from:sum:, from the nearer end (for stop + 1, from the run of start - 1 when that one is nearer).
	My runs and values are read from the Arrays I held when this method started; the runs of mine that the copy shortens (where it starts and where it ends, and my last one) are read before the first comparison, the other runs (also the zero runs before my first one) and the values after the comparisons. When my Arrays or my cache are not as this method left them after the first comparison (a value's = changed me through one of my messages: each of those that change me holds new Arrays after it or empties my cache, or, for coalesce, does both; but remove:ifAbsent: of a value whose run is longer than 1 takes 1 from that run in place and does neither), the rest is that code's: the first concatenation as made here, then , (self copyFrom: stop + 1 to: self size), so that the answer and my cache are that code's. What still differs is a change, during a comparison, to the Arrays of replacement, or one made in place to the slots of my Arrays read after the comparisons (before it makes new Arrays, coalesce adds two runs in place; addFirst: and addLast: of a value equal to my first or last one add 1 to that run in place), or a remove: as above during the first comparison (that code reads the runs after stop and my size after it, here they are read before), or any change of mine made in place during the second comparison: that code had copied them before, here they are read after.
	The copy itself is made after the comparisons by copyRuns:values:upTo:offset:with:values:merging:from:first:upTo:offset:merging:rest:stop:, sent to a new RunArray (basicNew), with primitives only (new:, replaceFrom:to:with:startingAt:), and the whole copies by takeRuns:values:, instead of RunArray class>>#runs:values: and copy, so that this method holds 13 temporaries, and the frames under each comparison are few. On Cog a call that crosses the end of a stack page moves its frames to another page, and does so at every call when the frame that makes the calls lies in the first half of its page: the more slots the frames under a send take, the more often. With the 29 temporaries of the version before, in one method, it happened at 13 of 182 depths of two small Text workloads where Pharo's code never crossed; now at 4"

	| myRuns myValues size replacementRuns replacementValues startRun startOffset stopRun first lastRunIndex lastRunOffset merge mergeLast |
	(self class == RunArray and: [ replacement class == RunArray and: [ replacement ~~ self ] ]) ifFalse: [ ^ nil ].
	(start class == SmallInteger and: [ stop class == SmallInteger ]) ifFalse: [ ^ nil ].
	(start >= 1 and: [ stop >= (start - 1) ]) ifFalse: [ ^ nil ].
	self isReadOnlyObject ifTrue: [ ^ nil ].
	myRuns := runs.
	myValues := values.
	(myRuns class == Array and: [ myValues class == Array ]) ifFalse: [ ^ nil ].
	"size: the number of my runs, until it is their sum"
	size := myRuns size.
	myValues size = size ifFalse: [ ^ nil ].
	replacementRuns := replacement runs.
	replacementValues := replacement values.
	(replacementRuns class == Array and: [ replacementValues class == Array ]) ifFalse: [ ^ nil ].
	replacementValues size = replacementRuns size ifFalse: [ ^ nil ].
	start > 1
		ifTrue: [
			size = 0 ifTrue: [ ^ nil ].
			(lastIndex isNil or: [ lastIndex class == SmallInteger and: [ lastIndex > 1 or: [ self cacheHoldsFirstRun ] ] ]) ifFalse: [ ^ nil ].
			size := self naturalSize.
			(size >= 0 and: [ start - 1 <= size ]) ifFalse: [ ^ nil ] ]
		ifFalse: [
			size = 0 ifFalse: [ size := self size ].
			(size class == SmallInteger and: [ size <= stop ]) ifTrue: [
				^ replacementRuns size = 0
					  ifTrue: [
						  RunArray basicNew takeRuns: (Array new: 0) values: (Array new: 0) ]
					  ifFalse: [
						  replacement shallowCopy takeRuns: replacementRuns shallowCopy values: replacementValues shallowCopy ] ] ].
	"Here I have runs, and stop is below my size when start = 1"
	((start > 1 or: [
		  size class == SmallInteger and: [
			  self hasNaturalRuns and: [ lastIndex isNil or: [ lastIndex class == SmallInteger and: [ lastIndex > (stop + 1) or: [ self cacheHoldsRunAt: size ] ] ] ] ] ]) and: [
		 replacementRuns size = 0 or: [ (replacementRuns at: 1) class == SmallInteger ] ]) ifFalse: [
		^ start > 1 ifFalse: [ (self copyFrom: 1 to: start - 1) , replacement , (self copyFrom: stop + 1 to: size) ] ].
	"The runs, as at:setRunOffsetAndValue: finds them: startRun and stopRun, nil when there is no prefix or no suffix"
	start > 1 ifTrue: [
		self loadCacheAt: start - 1 size: size from: nil sum: nil.
		startRun := lastRun.
		startOffset := lastOffset ].
	stop < size ifTrue: [
		(start > 1 and: [ stop + 2 - start <= (size - stop) ])
			ifTrue: [ self loadCacheAt: stop + 1 size: size from: startRun sum: start - 2 - startOffset ]
			ifFalse: [ self loadCacheAt: stop + 1 size: size from: nil sum: nil ].
		stopRun := lastRun.
		"first: the offset of stop + 1 in stopRun, then the length of the first run of the suffix"
		first := lastOffset.
		lastRunIndex := myRuns size.
		[ (myRuns at: lastRunIndex) = 0 ] whileTrue: [ lastRunIndex := lastRunIndex - 1 ].
		lastRunOffset := (myRuns at: lastRunIndex) - 1.
		first := stopRun = lastRunIndex
			         ifTrue: [ lastRunOffset - first + 1 ]
			         ifFalse: [ (myRuns at: stopRun) - first ] ].
	"(self copyFrom: 1 to: start - 1) , replacement"
	merge := false.
	mergeLast := false.
	start > 1 ifTrue: [
		lastIndex := start - 1.
		lastRun := startRun.
		lastOffset := startOffset.
		replacementRuns size > 0 ifTrue: [
			merge := (myValues at: startRun) ~= (replacementValues at: 1)
				         ifTrue: [ false ]
				         ifFalse: [ true ].
			(runs == myRuns and: [ values == myValues and: [ lastIndex == (start - 1) and: [ lastRun == startRun and: [ lastOffset == startOffset ] ] ] ]) ifFalse: [
				"The rest is that code's: no suffix made here, and mergeLast nil says so"
				stopRun := nil.
				mergeLast := nil ] ] ].
	"... , (self copyFrom: stop + 1 to: self size)"
	stopRun ifNotNil: [
		lastIndex := size.
		lastRun := lastRunIndex.
		lastOffset := lastRunOffset.
		replacementRuns size > 0
			ifTrue: [
				mergeLast := (replacementValues at: replacementRuns size) ~= (myValues at: stopRun)
					             ifTrue: [ false ]
					             ifFalse: [ true ] ]
			ifFalse: [
				start > 1 ifTrue: [
					mergeLast := (myValues at: startRun) ~= (myValues at: stopRun)
						             ifTrue: [ false ]
						             ifFalse: [ true ] ] ] ].
	^ RunArray basicNew copyRuns: myRuns values: myValues upTo: startRun offset: startOffset with: replacementRuns values: replacementValues merging: merge from: stopRun first: first upTo: lastRunIndex offset: lastRunOffset merging: mergeLast rest: (mergeLast ifNil: [ self ] ifNotNil: [ nil ]) stop: stop
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> copyRuns: myRuns values: myValues upTo: startRun offset: startOffset with: replacementRuns values: replacementValues merging: merge from: stopRun first: first upTo: lastRunIndex offset: lastRunOffset merging: mergeLast rest: receiver stop: stop [
	"The copy that copyReplaceRunsFrom:to:with: answers, made after its comparisons. startRun nil: no prefix; stopRun nil: no suffix; mergeLast nil: the rest is the code of copyReplaceFrom:to:with:"

	| replacementCount firstRun newRuns newValues index |
	replacementCount := replacementRuns size.
	startRun ifNotNil: [
		firstRun := 1.
		[ (myRuns at: firstRun) = 0 ] whileTrue: [ firstRun := firstRun + 1 ] ].
	index := replacementCount.
	startRun ifNotNil: [ index := index + startRun - firstRun + 1 ].
	merge ifTrue: [ index := index - 1 ].
	stopRun ifNotNil: [
		index := index + lastRunIndex - stopRun + 1.
		mergeLast ifTrue: [ index := index - 1 ] ].
	newRuns := Array new: index.
	newValues := Array new: index.
	index := 0.
	startRun ifNotNil: [
		index := startRun - firstRun + 1.
		index = 1
			ifTrue: [ newValues at: 1 put: (myValues at: firstRun) ]
			ifFalse: [
				newRuns replaceFrom: 1 to: index with: myRuns startingAt: firstRun.
				newValues replaceFrom: 1 to: index with: myValues startingAt: firstRun ].
		newRuns at: index put: startOffset + 1 ].
	replacementCount > 0 ifTrue: [
		merge
			ifTrue: [
				newRuns at: index put: (newRuns at: index) + (replacementRuns at: 1).
				newValues at: index put: (replacementValues at: 1).
				replacementCount > 1 ifTrue: [
					newRuns replaceFrom: index + 1 to: index + replacementCount - 1 with: replacementRuns startingAt: 2.
					newValues replaceFrom: index + 1 to: index + replacementCount - 1 with: replacementValues startingAt: 2.
					index := index + replacementCount - 1 ] ]
			ifFalse: [
				replacementCount = 1
					ifTrue: [
						newRuns at: index + 1 put: (replacementRuns at: 1).
						newValues at: index + 1 put: (replacementValues at: 1) ]
					ifFalse: [
						newRuns replaceFrom: index + 1 to: index + replacementCount with: replacementRuns startingAt: 1.
						newValues replaceFrom: index + 1 to: index + replacementCount with: replacementValues startingAt: 1 ].
				index := index + replacementCount ] ].
	stopRun ifNotNil: [
		mergeLast
			ifTrue: [ newRuns at: index put: (newRuns at: index) + first ]
			ifFalse: [
				index := index + 1.
				newRuns at: index put: first ].
		newValues at: index put: (myValues at: stopRun).
		stopRun = lastRunIndex ifFalse: [
			newRuns replaceFrom: index + 1 to: index + lastRunIndex - stopRun with: myRuns startingAt: stopRun + 1.
			newValues replaceFrom: index + 1 to: index + lastRunIndex - stopRun with: myValues startingAt: stopRun + 1.
			newRuns at: newRuns size put: lastRunOffset + 1 ] ].
	runs := newRuns.
	values := newValues.
	receiver ifNotNil: [ ^ self , (receiver copyFrom: stop + 1 to: receiver size) ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> hasNaturalRuns [
	"Whether each of my runs is a SmallInteger not below 0, for a receiver whose size (self size) is a SmallInteger: naturalRuns, under a handler of the error that it raises for a run that is not an Integer, for more than 8 runs; naturalSize, which checks the classes one by one, for fewer"

	^ runs size > 8
		  ifTrue: [ [ self naturalRuns ] on: Error do: [ :error | false ] ]
		  ifFalse: [ self naturalSize >= 0 ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> loadCacheAt: index size: size from: aRun sum: aSum [
	"Set lastIndex to index, and lastRun and lastOffset to what at:setRunOffsetAndValue: sets for index: the first run whose end reaches index, and the offset of index in it. My runs are SmallIntegers not below 0 whose sum is size, and 1 <= index <= size. The run is found from aRun, whose runs before it add up to aSum, or, when aRun is nil, from my first run or my last one, the end nearer index"

	| run sum length |
	aRun
		ifNil: [
			index * 2 <= size
				ifTrue: [
					run := 1.
					sum := 0 ]
				ifFalse: [
					run := runs size.
					sum := size - (runs at: run) ] ]
		ifNotNil: [
			run := aRun.
			sum := aSum ].
	[ sum >= index ] whileTrue: [
		run := run - 1.
		sum := sum - (runs at: run) ].
	[ sum + (length := runs at: run) < index ] whileTrue: [
		sum := sum + length.
		run := run + 1 ].
	lastIndex := index.
	lastRun := run.
	lastOffset := index - 1 - sum
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> takeRuns: newRuns values: newValues [
	"Hold newRuns and newValues, Arrays, as my runs and values, my cache left as it is: for a new RunArray, or a shallow copy of a RunArray (setRuns:setValues: also empties the cache)"

	runs := newRuns.
	values := newValues
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> naturalRuns [
	"Whether each of my runs is a SmallInteger not below 0, for a receiver whose size is known (self size, a SmallInteger): then their sum is that size. A run that is not an Integer is sent bitOr: and raises MessageNotUnderstood: the caller catches it. The loop is unrolled by 8 and does not add the runs: in the WebAssembly VM it takes less time than RunArray>>#size, which naturalRunsSize takes more than"

	| bits index limit |
	bits := 0.
	index := 1.
	limit := runs size - 7.
	[ index <= limit ] whileTrue: [
		bits := (((((((bits bitOr: (runs at: index)) bitOr: (runs at: index + 1)) bitOr: (runs at: index + 2)) bitOr: (runs at: index + 3)) bitOr: (runs at: index + 4)) bitOr: (runs at: index + 5)) bitOr: (runs at: index + 6)) bitOr: (runs at: index + 7).
		index := index + 8 ].
	limit := runs size.
	[ index <= limit ] whileTrue: [
		bits := bits bitOr: (runs at: index).
		index := index + 1 ].
	^ bits class == SmallInteger and: [ bits >= 0 ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> naturalRunsSize [
	"The sum of my runs, when each of them is a SmallInteger not below 0 and so is the sum; else -1. A run that is not an Integer is sent bitOr: before it is added, and raises MessageNotUnderstood: the caller catches it. The loop is unrolled by 8: of the loops that check the runs it is the fastest measured, 1.1 to 1.3 times the time of RunArray>>#size, which checks nothing, in the WebAssembly VM (for 20 to 600 runs), 1.2 times on Cog; a loop that tests the class of each run takes twice that time"

	| sum bits index limit run |
	sum := 0.
	bits := 0.
	index := 1.
	limit := runs size - 7.
	[ index <= limit ] whileTrue: [
		bits := bits bitOr: (run := runs at: index).
		sum := sum + run.
		bits := bits bitOr: (run := runs at: index + 1).
		sum := sum + run.
		bits := bits bitOr: (run := runs at: index + 2).
		sum := sum + run.
		bits := bits bitOr: (run := runs at: index + 3).
		sum := sum + run.
		bits := bits bitOr: (run := runs at: index + 4).
		sum := sum + run.
		bits := bits bitOr: (run := runs at: index + 5).
		sum := sum + run.
		bits := bits bitOr: (run := runs at: index + 6).
		sum := sum + run.
		bits := bits bitOr: (run := runs at: index + 7).
		sum := sum + run.
		index := index + 8 ].
	limit := runs size.
	[ index <= limit ] whileTrue: [
		bits := bits bitOr: (run := runs at: index).
		sum := sum + run.
		index := index + 1 ].
	^ (bits class == SmallInteger and: [ bits >= 0 and: [ sum class == SmallInteger ] ])
		  ifTrue: [ sum ]
		  ifFalse: [ -1 ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> naturalSize [
	"The sum of my runs, when each of them is a SmallInteger not below 0 and so is the sum; else -1. Up to 8 runs, their classes are checked one by one, which costs less than the handler; for more, naturalRunsSize, under a handler of the MessageNotUnderstood that it raises for a run that is not an Integer"

	| count size run length |
	count := runs size.
	count > 8 ifTrue: [ ^ [ self naturalRunsSize ] on: Error do: [ :error | -1 ] ].
	size := 0.
	run := 0.
	[ (run := run + 1) <= count ] whileTrue: [
		length := runs at: run.
		(length class == SmallInteger and: [ length >= 0 ]) ifFalse: [ ^ -1 ].
		size := size + length ].
	^ size class == SmallInteger
		  ifTrue: [ size ]
		  ifFalse: [ -1 ]
]
