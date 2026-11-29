Extension { #name : 'RunArray' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
RunArray >> copyReplaceFrom: start to: stop with: replacement [
	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind Text>>#replaceFrom:to:with:startingAt: (each nextPutAll: of a WriteStream on a Text), #replaceFrom:to:with:, #copyReplaceFrom:to:with: (and so Text>>#,), #addAttribute:from:to: and #removeAttribute:from:to:: the code below makes three RunArrays and two concatenations, and its at:setRunOffsetAndValue: and size walk my runs from the first one, twice, for every copy, so a Text built by appends takes a time quadratic in its runs. copyReplaceRunsFrom:to:with: makes the answer at once, after one sum of my runs, finding the runs of the copies from the nearer end: the same runs and values (the same objects), my cache left as the code below leaves it, the same values compared. It answers nil, and the code below, unchanged, runs, when VMPrimitiveOverrides hidden, and for the receivers, replacements and indexes it does not take (see there)"

	VMPrimitiveOverrides hidden ifFalse: [
		(self copyReplaceRunsFrom: start to: stop with: replacement) ifNotNil: [ :copy | ^ copy ] ].
	^(self copyFrom: 1 to: start - 1)
		, replacement
		, (self copyFrom: stop + 1 to: self size)
]
