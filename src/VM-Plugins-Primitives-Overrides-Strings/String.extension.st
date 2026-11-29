Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Strings' }
String >> substrings: separators [
	"Answer an array of non-empty substrings from the receiver separated by
	one or more characters from the 'separators' argument collection."

	"Override of Pharo's method (Collections-Strings), also behind #substrings (whose separators are CSSeparators): when I am exactly a ByteString or a ByteSymbol and the global variable VMPrimitiveStringOverridesMinimum is not nil (VMPrimitiveStringOverrides class>>#hidden:), the UtilsPlugin copies the pieces: for separators that are exactly a ByteString or a ByteSymbol (whose includes: compares the characters; by parts above 65,536 characters; an empty receiver answers a new empty Array at once), for an Array (of Characters below 256: VMPrimitiveStringOverrides class>>#substringsOf:byArray:) from 2 characters on, for a CharacterSet (VMPrimitiveStringOverrides class>>#substringsOf:byCharacterSet:) from the size in that variable on for CSSeparators (4 on Cog, 2 on the interpreter), from the size in VMPrimitiveStringOverridesSetMinimum on for the other sets (nil on Cog: never; 4 on the interpreter). The classes are compared first, each once, so that other receivers and separators reach Pharo's code after a few comparisons, without a send. Else, and when the primitive fails or those methods answer nil, Pharo's code below, unchanged, runs"

	| substrings substringStart kind size minimum |
	((kind := self class) == ByteString or: [ kind == ByteSymbol ]) ifTrue: [
		(minimum := VMPrimitiveStringOverridesMinimum) ifNotNil: [
			(kind := separators class) == CharacterSet
				ifTrue: [
					(separators == CSSeparators
						 ifTrue: [ minimum ]
						 ifFalse: [ VMPrimitiveStringOverridesSetMinimum ]) ifNotNil: [ :least |
						self size >= least ifTrue: [
							(VMPrimitiveStringOverrides substringsOf: self byCharacterSet: separators) ifNotNil: [ :pieces | ^ pieces ] ] ] ]
				ifFalse: [
					(kind == ByteString or: [ kind == ByteSymbol ]) ifTrue: [
						(size := self size) = 0 ifTrue: [ ^ Array new ].
						(size <= 65536
							 ifTrue: [ self primSplitBytesBy: separators inclusive: false ]
							 ifFalse: [ VMPrimitiveStringOverrides chunksOf: self byBytes: separators ]) ifNotNil: [ :pieces | ^ pieces ] ].
					(kind == Array and: [ self size > 1 ]) ifTrue: [
						(VMPrimitiveStringOverrides substringsOf: self byArray: separators) ifNotNil: [ :pieces | ^ pieces ] ] ] ] ].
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
