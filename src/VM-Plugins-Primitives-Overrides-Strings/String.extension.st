Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Strings' }
String >> substrings: separators [
	"Answer an array of non-empty substrings from the receiver separated by
	one or more characters from the 'separators' argument collection."

	"Override of Pharo's method (Collections-Strings), also behind #substrings (whose separators are CSSeparators), when the global variable VMPrimitiveStringOverridesMinimum is not nil (VMPrimitiveStringOverrides class>>#hidden:). When I am exactly a ByteString or a ByteSymbol: an empty receiver answers a new empty Array at once; the UtilsPlugin copies the pieces for separators that are exactly a ByteString or a ByteSymbol (whose includes: compares the characters; by parts above 65,536 characters), and for an Array (of Characters below 256: VMPrimitiveStringOverrides class>>#substringsOf:byArray:) from 2 characters on; a CharacterSet (exactly) is split by VMPrimitiveStringOverrides class>>#substringsOf:byCharacterSet:from:, by the UtilsPlugin from the size in that variable on for CSSeparators (8 on Cog, 4 on the interpreter), from the size in VMPrimitiveStringOverridesSetMinimum on for the other sets (nil on Cog: never; 8 on the interpreter), else by reading its map (String>>#substringsReadingMap:, String>>#substringsByMap:); every other case, and those whose methods answer nil, String>>#substringsByIncludes:, which sends the messages of Pharo's code, in its order, without its stream. When I am exactly a WideString or a WideSymbol: String>>#substringsByIncludes:. The global variable is read first, and the classes are compared each once, so that with the switch off (nil) and for other receivers Pharo's code below, unchanged, runs after a few comparisons, without a send"

	| substrings substringStart kind size minimum |
	(minimum := VMPrimitiveStringOverridesMinimum) ifNotNil: [
		((kind := self class) == ByteString or: [ kind == ByteSymbol ]) ifTrue: [
			(size := self size) = 0 ifTrue: [ ^ Array new ].
			(kind := separators class) == CharacterSet
				ifTrue: [
					(VMPrimitiveStringOverrides
						 substringsOf: self
						 byCharacterSet: separators
						 from: (separators == CSSeparators
								  ifTrue: [ minimum ]
								  ifFalse: [ VMPrimitiveStringOverridesSetMinimum ])) ifNotNil: [ :pieces | ^ pieces ] ]
				ifFalse: [
					(kind == ByteString or: [ kind == ByteSymbol ]) ifTrue: [
						(size <= 65536
							 ifTrue: [ self primSplitBytesBy: separators inclusive: false ]
							 ifFalse: [ VMPrimitiveStringOverrides chunksOf: self byBytes: separators ]) ifNotNil: [ :pieces | ^ pieces ] ].
					(kind == Array and: [ size > 1 ]) ifTrue: [
						(VMPrimitiveStringOverrides substringsOf: self byArray: separators) ifNotNil: [ :pieces | ^ pieces ] ] ].
			^ self substringsByIncludes: separators ].
		(kind == WideString or: [ kind == WideSymbol ]) ifTrue: [ ^ self substringsByIncludes: separators ] ].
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
