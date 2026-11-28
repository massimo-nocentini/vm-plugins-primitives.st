Extension { #name : 'RxmBranch' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
RxmBranch >> matchAgainst: aMatcher [
	"Match the longest match of `next' or `alternative'. Fail the alternative if the alternative is nil."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind every regex with an alternative, *, + or ?: the code below copies all the markers of the matcher (currentState) when it is entered and again when next matched, to restore them. The fast path keeps the position only: a link is always entered with all the markers empty, and leaves them so when it fails (RxMatcher>>#takeMarkers), so the markers of the first match are taken (takeMarkers) before the alternative matches, and given back (putMarkers:) when the first match is kept. Same answer, position and markers as the code below, unchanged, which runs when VMPrimitiveOverrides hidden"

	| original firstMatch firstMatchPos |
	VMPrimitiveOverrides hidden ifFalse: [
		| position positions |
		alternative ifNil: [ ^ next matchAgainst: aMatcher ].
		position := aMatcher position.
		(next matchAgainst: aMatcher) ifFalse: [ ^ alternative matchAgainst: aMatcher ].
		firstMatchPos := aMatcher position.
		positions := aMatcher takeMarkers.
		aMatcher restorePosition: position.
		(alternative matchAgainst: aMatcher) ifFalse: [
			aMatcher
				putMarkers: positions;
				restorePosition: firstMatchPos.
			^ true ].
		firstMatchPos >= aMatcher position ifTrue: [
			aMatcher
				takeMarkers;
				putMarkers: positions;
				restorePosition: firstMatchPos ].
		^ true ].

	original := aMatcher currentState.
	(next matchAgainst: aMatcher)
		ifFalse: [^alternative isNotNil and: [alternative matchAgainst: aMatcher]].
	alternative ifNil: [^true].
	firstMatch := aMatcher currentState.
	firstMatchPos := aMatcher position.
	aMatcher restoreState: original.
	(alternative matchAgainst: aMatcher)
		ifFalse: [
			aMatcher restoreState: firstMatch.
			^true].
	firstMatchPos >= aMatcher position
		ifTrue: [
			aMatcher restoreState: firstMatch.
			^true].
	^true
]
