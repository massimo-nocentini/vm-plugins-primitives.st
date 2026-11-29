Extension { #name : 'RunArray' }

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> cacheHoldsRunAt: position size: size [
	"Whether my lastRun and lastOffset are those that at:setRunOffsetAndValue: finds for lastIndex, a SmallInteger, from my first run (my runs being SmallIntegers not below 0 that add up to size): then it finds from them what it finds from my first run, for every index from lastIndex on. position is an Array of two slots that seekRunOf:at: may use"

	| index |
	index := lastIndex.
	index < 1 ifTrue: [ ^ lastRun == 1 and: [ lastOffset == (index - 1) ] ].
	index > size ifTrue: [ ^ lastRun == (runs size + 1) and: [ lastOffset == (index - 1 - size) ] ].
	self startSeekOf: index at: position size: size.
	self seekRunOf: index at: position.
	^ lastRun == (position at: 1) and: [ lastOffset == (index - 1 - (position at: 2)) ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> copyReplaceRunsFrom: start to: stop with: replacement [
	"The answer of the code of RunArray>>#copyReplaceFrom:to:with:, (self copyFrom: 1 to: start - 1) , replacement , (self copyFrom: stop + 1 to: self size), made at once from my runs and those of replacement; or nil, when that code must run.
	The answer is a new RunArray with the runs and the values of that code's (the values are the same objects), and its cache empty, as that code's. My lastIndex, lastRun and lastOffset end as that code's at:setRunOffsetAndValue: leaves them: at my size when stop is below it, else at start - 1, and before each comparison of two values they are as they are there before it. The values compared with ~= are those that the two concatenations compare, in their order, and their answers are taken as ifTrue: takes them. Nothing is answered or done before the checks below, which send no message to my runs or values.
	When start = 1, (self copyFrom: 1 to: 0) , replacement makes a copy of replacement and touches nothing of mine, so self size, the first thing that code sends to me, is sent first here: when it answers a SmallInteger that stop reaches (the whole copy, as Text>>#addAttribute: makes), that code answers a copy of replacement (its cache included), or an empty RunArray when replacement has no runs, without touching my cache: so here, then; else that code runs here with this size (it compares stop + 1 with it, as its copyFrom:to: does), so that self size is sent once.
	For start > 1 the answer is made when I and replacement are RunArrays (not of a subclass) holding Arrays of the same size as their runs, replacement is not me, every run of mine is a SmallInteger not below 0 and so is their sum, my size (naturalRunsSize for more than 8 runs), start - 1 <= stop, start - 1 <= my size, I am not read-only (that code's at:setRunOffsetAndValue: writes my cache), the first and the last run of replacement, which that code may add to a run of mine, are SmallIntegers, and the first at:setRunOffsetAndValue: of that code (of index 1) ignores my cache (lastIndex nil, or a SmallInteger after 1) or the cache holds the run and offset of lastIndex (cacheHoldsRunAt:size:). Then the runs that at:setRunOffsetAndValue: finds, the first one whose end reaches the index, are found from the sums of the runs before them, from the nearer end, as seekRunOf:at: finds them"

	| count size replacementRuns replacementValues replacementCount prefix suffix target run sum length firstRun startRun startOffset stopRun stopOffset lastRunIndex lastRunOffset merge mergeLast total newRuns newValues index first |
	(self class == RunArray and: [ replacement class == RunArray and: [ replacement ~~ self ] ]) ifFalse: [ ^ nil ].
	(start class == SmallInteger and: [ stop class == SmallInteger ]) ifFalse: [ ^ nil ].
	(start >= 1 and: [ stop >= (start - 1) ]) ifFalse: [ ^ nil ].
	(runs class == Array and: [ values class == Array ]) ifFalse: [ ^ nil ].
	count := runs size.
	(count > 0 and: [ values size = count ]) ifFalse: [ ^ nil ].
	replacementRuns := replacement runs.
	replacementValues := replacement values.
	(replacementRuns class == Array and: [ replacementValues class == Array ]) ifFalse: [ ^ nil ].
	replacementCount := replacementRuns size.
	replacementValues size = replacementCount ifFalse: [ ^ nil ].
	start = 1 ifTrue: [
		size := self size.
		(size class == SmallInteger and: [ size <= stop ]) ifTrue: [
			^ replacementCount = 0
				  ifTrue: [ RunArray new ]
				  ifFalse: [ replacement copy ] ].
		^ (self copyFrom: 1 to: start - 1) , replacement , (self copyFrom: stop + 1 to: size) ].
	count <= 8
		ifTrue: [
			"a few runs: their classes are checked one by one, which costs less than the handler"
			size := 0.
			run := 0.
			[ (run := run + 1) <= count ] whileTrue: [
				length := runs at: run.
				(length class == SmallInteger and: [ length >= 0 ]) ifFalse: [ ^ nil ].
				size := size + length ].
			size class == SmallInteger ifFalse: [ ^ nil ] ]
		ifFalse: [
			size := [ self naturalRunsSize ] on: Error do: [ :error | -1 ].
			size < 0 ifTrue: [ ^ nil ] ].
	start - 1 > size ifTrue: [ ^ nil ].
	prefix := start > 1.
	suffix := stop < size.
	(replacementCount = 0 or: [ (replacementRuns at: 1) class == SmallInteger and: [ (replacementRuns at: replacementCount) class == SmallInteger ] ]) ifFalse: [ ^ nil ].
	self isReadOnlyObject ifTrue: [ ^ nil ].
	(lastIndex isNil or: [ lastIndex class == SmallInteger and: [ lastIndex > (prefix ifTrue: [ 1 ] ifFalse: [ stop + 1 ]) ] ]) ifFalse: [
		lastIndex class == SmallInteger ifFalse: [ ^ nil ].
		(self cacheHoldsRunAt: (Array new: 2) size: size) ifFalse: [ ^ nil ] ].
	"The runs, as seekRunOf:at: finds them, in place"
	prefix ifTrue: [
		firstRun := 1.
		[ (runs at: firstRun) = 0 ] whileTrue: [ firstRun := firstRun + 1 ].
		target := start - 1.
		target * 2 <= size
			ifTrue: [
				run := firstRun.
				sum := 0 ]
			ifFalse: [
				run := count.
				sum := size - (runs at: count) ].
		[ sum >= target ] whileTrue: [
			run := run - 1.
			sum := sum - (runs at: run) ].
		[ sum + (length := runs at: run) < target ] whileTrue: [
			sum := sum + length.
			run := run + 1 ].
		startRun := run.
		startOffset := start - 2 - sum ].
	suffix ifTrue: [
		target := stop + 1.
		(prefix and: [ stop + 2 - start <= (size - stop) ]) ifFalse: [
			target * 2 <= size
				ifTrue: [
					run := 1.
					sum := 0 ]
				ifFalse: [
					run := count.
					sum := size - (runs at: count) ] ].
		[ sum >= target ] whileTrue: [
			run := run - 1.
			sum := sum - (runs at: run) ].
		[ sum + (length := runs at: run) < target ] whileTrue: [
			sum := sum + length.
			run := run + 1 ].
		stopRun := run.
		stopOffset := stop - sum.
		lastRunIndex := count.
		[ (runs at: lastRunIndex) = 0 ] whileTrue: [ lastRunIndex := lastRunIndex - 1 ].
		lastRunOffset := (runs at: lastRunIndex) - 1 ].
	"(self copyFrom: 1 to: start - 1) , replacement"
	merge := false.
	prefix ifTrue: [
		lastIndex := start - 1.
		lastRun := startRun.
		lastOffset := startOffset.
		replacementCount > 0 ifTrue: [
			merge := (values at: startRun) ~= (replacementValues at: 1)
				ifTrue: [ false ]
				ifFalse: [ true ] ] ].
	"... , (self copyFrom: stop + 1 to: self size)"
	mergeLast := false.
	suffix ifTrue: [
		lastIndex := size.
		lastRun := lastRunIndex.
		lastOffset := lastRunOffset.
		replacementCount > 0
			ifTrue: [
				mergeLast := (replacementValues at: replacementCount) ~= (values at: stopRun)
					ifTrue: [ false ]
					ifFalse: [ true ] ]
			ifFalse: [
				prefix ifTrue: [
					mergeLast := (values at: startRun) ~= (values at: stopRun)
						ifTrue: [ false ]
						ifFalse: [ true ] ] ] ].
	total := replacementCount.
	prefix ifTrue: [ total := total + startRun - firstRun + 1 ].
	suffix ifTrue: [ total := total + lastRunIndex - stopRun + 1 ].
	merge ifTrue: [ total := total - 1 ].
	mergeLast ifTrue: [ total := total - 1 ].
	newRuns := Array new: total.
	newValues := Array new: total.
	index := 0.
	prefix ifTrue: [
		index := startRun - firstRun + 1.
		index = 1
			ifTrue: [ newValues at: 1 put: (values at: firstRun) ]
			ifFalse: [
				newRuns replaceFrom: 1 to: index with: runs startingAt: firstRun.
				newValues replaceFrom: 1 to: index with: values startingAt: firstRun ].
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
	suffix ifTrue: [
		first := stopRun = lastRunIndex
			ifTrue: [ lastRunOffset - stopOffset + 1 ]
			ifFalse: [ (runs at: stopRun) - stopOffset ].
		mergeLast
			ifTrue: [ newRuns at: index put: (newRuns at: index) + first ]
			ifFalse: [
				index := index + 1.
				newRuns at: index put: first ].
		newValues at: index put: (values at: stopRun).
		stopRun = lastRunIndex ifFalse: [
			newRuns replaceFrom: index + 1 to: index + lastRunIndex - stopRun with: runs startingAt: stopRun + 1.
			newValues replaceFrom: index + 1 to: index + lastRunIndex - stopRun with: values startingAt: stopRun + 1.
			newRuns at: total put: lastRunOffset + 1 ] ].
	^ RunArray runs: newRuns values: newValues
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
RunArray >> seekRunOf: index at: position [
	"position holds a run and the sum of the runs before it; move it to the first run whose end reaches index, the run in which at:setRunOffsetAndValue: finds index. My runs are SmallIntegers not below 0, and index is between 1 and their sum"

	| run sum length |
	run := position at: 1.
	sum := position at: 2.
	[ sum >= index ] whileTrue: [
		run := run - 1.
		sum := sum - (runs at: run) ].
	[ sum + (length := runs at: run) < index ] whileTrue: [
		sum := sum + length.
		run := run + 1 ].
	position at: 1 put: run; at: 2 put: sum
]

{ #category : '*VM-Plugins-Primitives-Overrides-Text-Support' }
RunArray >> startSeekOf: index at: position size: size [
	"Put position at my first run or at my last one, the end nearer index, for seekRunOf:at: (size is the sum of my runs)"

	index * 2 <= size
		ifTrue: [ position at: 1 put: 1; at: 2 put: 0 ]
		ifFalse: [ position at: 1 put: runs size; at: 2 put: size - (runs at: runs size) ]
]
