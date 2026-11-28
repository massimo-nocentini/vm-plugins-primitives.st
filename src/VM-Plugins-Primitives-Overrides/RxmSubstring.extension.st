Extension { #name : 'RxmSubstring' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
RxmSubstring >> matchAgainst: aMatcher [
	"Match if my sample stream is exactly the current prefix
	of the matcher stream's contents."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind the characters and strings of a regex: the code below copies all the markers of the matcher (currentState), to restore them when it fails. A link that fails leaves the markers as it found them (see RxmPredicate>>#matchAgainst:), so the fast path keeps and restores the position only, and compares the characters of the sample by index (the same comparisons, in the same order, as through its stream). Same answer, position and markers as the code below, unchanged, which runs when VMPrimitiveOverrides hidden"

	| originalState sampleStream mismatch |
	VMPrimitiveOverrides hidden ifFalse: [
		| position index size |
		position := aMatcher position.
		index := 0.
		size := sample size.
		[ index < size and: [ aMatcher atEnd not and: [ compare value: (sample at: index + 1) value: aMatcher next ] ] ]
			whileTrue: [ index := index + 1 ].
		(index = size and: [ next matchAgainst: aMatcher ]) ifTrue: [ ^ true ].
		aMatcher restorePosition: position.
		^ false ].
	originalState := aMatcher currentState.
	sampleStream := self sampleStream.
	mismatch := false.
	[ sampleStream atEnd or: [ aMatcher atEnd or: [ mismatch := (compare value: sampleStream next value: aMatcher next) not ] ] ] whileFalse.
	^ (mismatch not and: [ sampleStream atEnd and: [ next matchAgainst: aMatcher ] ])
		ifTrue: [ true ]
		ifFalse: [ aMatcher restoreState: originalState.
			false ]
]
