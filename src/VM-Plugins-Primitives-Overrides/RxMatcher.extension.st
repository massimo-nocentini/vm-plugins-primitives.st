Extension { #name : 'RxMatcher' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
RxMatcher >> proceedSearchingStream: aStream [

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind copyWithRegex:matchesReplacedWith: and copyWithRegex:matchesTranslatedUsing:: tryMatch makes new markers at every position tried; the fast path tries the positions after a failure that left the markers empty with tryMatchAgain, which keeps them, and after 16 positions, with more to try, lets the optimizer look several leading characters up in a map (RxMatchOptimizer>>#usePrefixMap). Both loops send atEnd to the stream once per position, as the code below does. Same answer, position and markers as the code below, unchanged, which runs when VMPrimitiveOverrides hidden"

	| position |
	VMPrimitiveOverrides hidden ifFalse: [
		| again tries |
		position := aStream position.
		again := false.
		tries := 0.
		[
		aStream atEnd ifTrue: [ ^ again ifTrue: [ self tryMatchAgain ] ifFalse: [ self tryMatch ] ].
		tries < 16 ] whileTrue: [
			(again ifTrue: [ self tryMatchAgain ] ifFalse: [ self tryMatch ]) ifTrue: [ ^ true ].
			again ifFalse: [ again := self markersAreEmpty ].
			aStream position: position; next.
			position := aStream position.
			tries := tries + 1 ].
		startOptimizer ifNotNil: [ :optimizer | optimizer usePrefixMap ].
		[
		(again ifTrue: [ self tryMatchAgain ] ifFalse: [ self tryMatch ]) ifTrue: [ ^ true ].
		again ifFalse: [ again := self markersAreEmpty ].
		aStream position: position; next.
		position := aStream position.
		aStream atEnd ] whileFalse.
		^ again ifTrue: [ self tryMatchAgain ] ifFalse: [ self tryMatch ] ].
	position := aStream position.
	[aStream atEnd] whileFalse:
		[self tryMatch ifTrue: [^true].
		aStream position: position; next.
		position := aStream position].
	"Try match at the very stream end too!"
	self tryMatch ifTrue: [^true].
	^false
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
RxMatcher >> searchStream: aStream [
	"Search the stream for occurrence of something matching myself.
	After the search has occurred, stop positioned after the end of the
	matched substring. Answer a Boolean indicating success."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind search:, matchesIn:, matchingRangesIn:, split:indicesDo: and the inline parser of Microdown: tryMatch makes new markers at every position tried; the fast path tries the positions after the first with tryMatchAgain, which keeps the empty markers that the failure of the first left (the first has no markers before it to be a duplicate of), and after 16 positions, with more to try, lets the optimizer look several leading characters up in a map (RxMatchOptimizer>>#usePrefixMap). Both loops send atEnd to the stream once per position, as the code below does. Same answer, position and markers as the code below, unchanged, which runs when VMPrimitiveOverrides hidden"

	| position |
	VMPrimitiveOverrides hidden ifFalse: [
		| tries |
		stream := aStream.
		position := aStream position.
		markerPositions := nil.
		aStream atEnd ifTrue: [ ^ self tryMatch ].
		self tryMatch ifTrue: [ ^ true ].
		aStream position: position; next.
		position := aStream position.
		tries := 1.
		[
		aStream atEnd ifTrue: [ ^ self tryMatchAgain ].
		tries < 16 ] whileTrue: [
			self tryMatchAgain ifTrue: [ ^ true ].
			aStream position: position; next.
			position := aStream position.
			tries := tries + 1 ].
		startOptimizer ifNotNil: [ :optimizer | optimizer usePrefixMap ].
		[
		self tryMatchAgain ifTrue: [ ^ true ].
		aStream position: position; next.
		position := aStream position.
		aStream atEnd ] whileFalse.
		^ self tryMatchAgain ].
	stream := aStream.
	position := aStream position.
	markerPositions := nil.
	[aStream atEnd] whileFalse:
		[self tryMatch ifTrue: [^true].
		aStream position: position; next.
		position := aStream position].
	"Try match at the very stream end too!"
	self tryMatch ifTrue: [^true].
	^false
]
