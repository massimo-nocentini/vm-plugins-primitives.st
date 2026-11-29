Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
String >> substrings: separators [
	"Answer an array of non-empty substrings from the receiver separated by
	one or more characters from the 'separators' argument collection."

	"Override of Pharo's method (Collections-Strings), also behind #substrings (whose separators are a CharacterSet): when I am exactly a ByteString or a ByteSymbol, and separators exactly a ByteString or a ByteSymbol (whose includes: compares the characters) or a CharacterSet, the UtilsPlugin copies the pieces (primSplitBytesBy:inclusive:; for a CharacterSet, substringsByCharacterSet:, from VMPrimitiveOverrides strtokSetSize characters on: 3 on Cog, where for fewer the check of the set costs more than Pharo's code, 1 on the interpreter); an empty receiver answers a new empty Array at once. The classes are compared first, each once, so that other receivers and separators reach Pharo's code after a few comparisons, without a send. Else, and when the primitive fails or substringsByCharacterSet: does not know the set yet, Pharo's code below, unchanged, runs"

	| substrings substringStart kind size |
	((kind := self class) == ByteString or: [ kind == ByteSymbol ]) ifTrue: [
		((kind := separators class) == ByteString or: [ kind == ByteSymbol ])
			ifTrue: [
				VMPrimitiveOverrides usesStrtok ifTrue: [
					self size = 0 ifTrue: [ ^ Array new ].
					(self primSplitBytesBy: separators inclusive: false) ifNotNil: [ :pieces | ^ pieces ] ] ]
			ifFalse: [
				kind == CharacterSet ifTrue: [
					(size := self size) = 0
						ifTrue: [ VMPrimitiveOverrides usesStrtok ifTrue: [ ^ Array new ] ]
						ifFalse: [
							size >= VMPrimitiveOverrides strtokSetSize ifTrue: [
								(self substringsByCharacterSet: separators) ifNotNil: [ :pieces | ^ pieces ] ] ] ] ] ].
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
