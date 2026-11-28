Extension { #name : 'RxmPredicate' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
RxmPredicate >> matchAgainst: aMatcher [
	"Match if the predicate block evaluates to true when given the
	current stream character as the argument."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind every character class, ., \w, \d... of a regex: the code below copies all the markers of the matcher (currentState) for each character it tries, to restore them when it fails. A link that fails leaves the markers as it found them (they are added only by a marker whose rest matched, and taken back by a branch or a lookahead that does not keep them), so the fast path keeps and restores the position only. Same answer, position and markers as the code below, unchanged, which runs when VMPrimitiveOverrides hidden"

	| original |
	VMPrimitiveOverrides hidden ifFalse: [
		| position |
		position := aMatcher position.
		(aMatcher atEnd not and: [ (predicate value: aMatcher next) and: [ next matchAgainst: aMatcher ] ]) ifTrue: [ ^ true ].
		aMatcher restorePosition: position.
		^ false ].
	original := aMatcher currentState.
	^ (aMatcher atEnd not and: [ (predicate value: aMatcher next) and: [ next matchAgainst: aMatcher ] ])
		ifTrue: [ true ]
		ifFalse: [ aMatcher restoreState: original.
			false ]
]
