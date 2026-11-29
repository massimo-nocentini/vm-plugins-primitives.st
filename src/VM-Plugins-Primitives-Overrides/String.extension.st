Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
String >> substrings: separators [
	"Answer an array of non-empty substrings from the receiver separated by
	one or more characters from the 'separators' argument collection."

	"Override of Pharo's method (Collections-Strings), also behind #substrings (whose separators are a CharacterSet): for a ByteString or a ByteSymbol and separators that are a ByteString, a ByteSymbol or a CharacterSet, the UtilsPlugin copies the pieces (substringsBySeparatorBytes:); else, and when the primitive fails, Pharo's code below, unchanged, runs"

	| substrings substringStart |
	VMPrimitiveOverrides hidden ifFalse: [
		(self substringsBySeparatorBytes: separators) ifNotNil: [ :pieces | ^ pieces ] ].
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
