Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
String >> substrings: separators [
	"Answer an array of non-empty substrings from the receiver separated by
	one or more characters from the 'separators' argument collection."

	"Override of Pharo's method (Collections-Strings), also behind #substrings (whose separators are a CharacterSet): when I am exactly a ByteString or a ByteSymbol, and separators exactly a ByteString or a ByteSymbol (whose includes: compares the characters) or a CharacterSet, the UtilsPlugin copies the pieces (primSplitBytesBy:inclusive:; for a CharacterSet, substringsByCharacterSet:, from 3 characters on: for fewer, the check of the set's map costs more than Pharo's code). The classes are compared first, so that other receivers and separators reach Pharo's code after a few comparisons, without a send. Else, and when the primitive fails, Pharo's code below, unchanged, runs"

	| substrings substringStart |
	(self class == ByteString or: [ self class == ByteSymbol ]) ifTrue: [
		(separators class == ByteString or: [ separators class == ByteSymbol ])
			ifTrue: [
				VMPrimitiveOverrides usesStrtok ifTrue: [
					(self primSplitBytesBy: separators inclusive: false) ifNotNil: [ :pieces | ^ pieces ] ] ]
			ifFalse: [
				(separators class == CharacterSet and: [ self size > 2 and: [ VMPrimitiveOverrides usesStrtok ] ]) ifTrue: [
					(self substringsByCharacterSet: separators) ifNotNil: [ :pieces | ^ pieces ] ] ] ].
	substrings := (Array new: 10) writeStream.
	1 to: self size do: [ :i |
		| nextChar |
		nextChar := self at: i.
		(separators includes: nextChar)
			ifTrue: [
				substringStart
					ifNotNil: [
						substrings nextPut: (self copyFrom: substringStart to: i - 1).
						substringStart := nil ] ]
			ifFalse: [ substringStart ifNil: [ substringStart := i ] ] ].
	substringStart
		ifNotNil: [ substrings nextPut: (self copyFrom: substringStart to: self size) ].
	^ substrings contents
]
