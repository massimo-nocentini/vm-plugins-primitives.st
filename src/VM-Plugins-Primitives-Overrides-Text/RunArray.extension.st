Extension { #name : 'RunArray' }

{ #category : '*VM-Plugins-Primitives-Overrides-Text' }
RunArray >> copyReplaceFrom: start to: stop with: replacement [
	"Override of Pharo's method (Text-Core; Collections-Sequenceable in Pharo 12), behind Text>>#replaceFrom:to:with:startingAt: (each nextPutAll: of a WriteStream on a Text), #replaceFrom:to:with:, #copyReplaceFrom:to:with: (and so Text>>#,), #addAttribute:from:to: (and so #addAttribute:) and #removeAttribute:from:to:: the code below makes three RunArrays and two concatenations, and its at:setRunOffsetAndValue: and size walk my runs from the first one, twice, for every copy, so a Text built by appends takes a time quadratic in its runs. copyReplaceRunsFrom:to:with: makes the answer at once, after one sum of my runs (for start = 1, after self size and a check of my runs), finding the runs of the copies from the nearer end: the same runs and values (the same objects), my cache left as the code below leaves it, the same values compared. The global variable VMPrimitiveTextOverridesRuns, read without a message, is nil while VMPrimitiveOverrides is hidden and after VM-Plugins-Primitives-Overrides-Text-Support is removed, else the number of my runs from which the copy is made so (VMPrimitiveTextOverrides class>>#runsMinimumOfThisVM: 0 on Cog, 100 on the interpreter). When it is nil, when I have fewer runs (runs size, which the code below sends too), or when the helper answers nil, the code below, unchanged, runs"

	VMPrimitiveTextOverridesRuns ifNotNil: [ :minimum |
		runs size >= minimum ifTrue: [
			(self copyReplaceRunsFrom: start to: stop with: replacement) ifNotNil: [ :copy | ^ copy ] ] ].
	^(self copyFrom: 1 to: start - 1)
		, replacement
		, (self copyFrom: stop + 1 to: self size)
]
