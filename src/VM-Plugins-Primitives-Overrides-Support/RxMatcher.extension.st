Extension { #name : 'RxMatcher' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatcher >> markersAreEmpty [
	"Whether no marker has a position, as after a tryMatch that failed (not one that found the match it had found before)"

	^ markerPositions allSatisfy: [ :each | each isEmpty ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatcher >> putMarkers: positions [
	"Give back to the markers, which are empty, the positions that takeMarkers answered (nil: none)"

	positions ifNil: [ ^ self ].
	1 to: positions size do: [ :index |
		(positions at: index) ifNotNil: [ :each | (markerPositions at: index) addAllFirst: each ] ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatcher >> restorePosition: anInteger [
	"Put the stream back at anInteger, as restoreState: does with the position that currentState remembered"

	stream position: anInteger
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatcher >> takeMarkers [
	"Empty the markers and answer their positions, for putMarkers:: an Array with, for each marker, nil or its positions in their order; nil when every marker was empty.
	The overrides of RxmBranch>>#matchAgainst: and RxmLookahaed>>#matchAgainst: send it instead of restoring a copy of the markers (currentState) of when they were entered, because every link is entered with all the markers empty: tryMatch starts with empty markers, a marker adds its position only after the rest of the match succeeded, on the way back, a branch and a lookahead take the positions back before they match on, and a link that fails leaves the markers as it found them"

	| positions |
	1 to: markerPositions size do: [ :index |
		| each |
		each := markerPositions at: index.
		each isEmpty ifFalse: [
			positions ifNil: [ positions := Array new: markerPositions size ].
			positions at: index put: (each removeFirst: each size) ] ].
	^ positions
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
RxMatcher >> tryMatchAgain [
	"tryMatch, at the next position of a search whose previous tryMatch failed and left the markers empty, which nobody else has seen: the same matching and check for duplicates, without new markers. The previous markers were empty, so the match is a duplicate only when the markers are still empty"

	lastResult := startOptimizer
		ifNil: [ matcher matchAgainst: self ]
		ifNotNil: [ ( startOptimizer canStartMatch: stream peek in: self ) and: [ matcher matchAgainst: self ] ].
	( lastResult and: [ self markersAreEmpty ] ) ifTrue: [ lastResult := false ].
	^ lastResult
]
