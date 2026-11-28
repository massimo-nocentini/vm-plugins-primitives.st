Extension { #name : 'RxmLookahaed' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
RxmLookahaed >> matchAgainst: aMatcher [
	"Match if the predicate block evaluates to true when given the
	current stream character as the argument."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind (?!...): instead of a copy of all the markers of the matcher (currentState), the fast path keeps the position only, and after the lookahead empties the markers again (RxMatcher>>#takeMarkers: a link is always entered with all the markers empty). Same answer, position and markers as the code below, unchanged, which runs when VMPrimitiveOverrides hidden"

	| original result |
	VMPrimitiveOverrides hidden ifFalse: [
		| position |
		position := aMatcher position.
		(result := lookahead matchAgainst: aMatcher) ifTrue: [ aMatcher takeMarkers ].
		aMatcher restorePosition: position.
		^ result not and: [ next matchAgainst: aMatcher ] ].
	original := aMatcher currentState.
	result := lookahead matchAgainst: aMatcher.
	aMatcher restoreState: original.
	^ result not
		and: [ next matchAgainst: aMatcher ]
]
