"
I hold what the overrides of the package `VM-Plugins-Primitives-Overrides` share. The package replaces methods of Pharo (12 to 15, where their code is the same) so that they use primitives the Pharo VM of massimo-nocentini/pharo-vm already has, and answer what Pharo's code answers:

- `SequenceableCollection>>#sort` and `#sorted`, `OrderedCollection>>#sort` and `SortedCollection>>#reSort` (behind `asSortedCollection`, `as: SortedCollection`, `addAll:` without a sort block) sort an `Array` of numbers or of strings with `primitiveSortObjects` of the `TimSortPlugin`;
- `ZnBase64Encoder>>#encode:` and `#decode:` (behind `base64Encoded` and `base64Decoded`) go through `primitiveBase64Encode` and `primitiveBase64Decode` of the `SimdUTFPlugin` when the configuration and the input are ones that SimdUTF answers exactly as Zinc does;
- `MD5>>#initialize` copies its literal state, so that the `MD5Plugin` can update it (Pharo's literal is read-only and shared by every instance);
- `SmallInteger>>#printStringBase:` (behind `printString`), `#printOn:base:length:padded:` (behind `printOn:`, `printStringBase:length:padded:`, `printPaddedWith:to:` and the printing of LargeIntegers) and `#printStringBase:nDigits:` let `primitive_printinteger` of the `UtilsPlugin` (version 1.2) write the characters; `printStringBase:nDigits:` also puts Characters with `at:put:` (Pharo's `byteAt:put:` of a Character fails its primitive on every digit);
- `Float>>#printOn:base:` (behind `printOn:` and `displayString`), `Number>>#printStringBase:` (behind `printString` of Floats) and `Float>>#absPrintExactlyOn:base:` (behind `storeOn:`) let `primitive_printfloat` of the `UtilsPlugin` (version 1.3) write the shortest digits of a Float in base 10 with Pharo's layout, when the policy is the exact one;
- `NumberParser>>#nextNumber` (behind the literals of the compiler and `NumberParser parse:`), `#nextIntegerBase:` and `#nextIntegerBase:ifFail:`, and before them `Number class>>#readFrom:` (behind `String>>#asNumber` and `Float readFrom:`), `#readFrom:ifFail:`, `Integer class>>#readFrom:base:` (behind `Integer readFrom:`) and `#readFrom:ifFail:` let `primitive_parsenumber` of the `UtilsPlugin` (version 1.3) read the decimal SmallIntegers and Floats of a ByteString or of a ReadStream on one;
- `FastInflateStream>>#decompressBlock:with:`, `CRC class>>#update:from:to:in:`, `Adler32 class>>#update:from:to:in:`, `ZipWriteStream>>#deflateBlock:chainLength:goodMatch:`, `DeflateStream>>#updateHashTable:delta:` and `ZipEncoder>>#privateSendBlock:with:with:with:` name the primitives of the `ZipPlugin` again before Pharo's code (Pharo 12 to 14 have these pragmas, Pharo 15 removed them and the method of ZipWriteStream): gzip, zlib, zip archives, PNG and Monticello's .mcz;
- `ChunkReadStream>>#next` (Pharo 14 and later, package `VM-Plugins-Primitives-Overrides-Pharo14`) and `#basicNextChunk` (Pharo 12 and 13, package `VM-Plugins-Primitives-Overrides-Pharo12`), behind `sourceCode` and the reading of `.st` files: a chunk in the buffer of a `ZnBufferedReadStream` is found with `primitiveIndexOfAsciiInString` and decoded by `primitiveDecode` of the `SimdUTFPlugin` (`nextChunkFrom:`);
- `readStreamAtFileIndex:atPosition:ifPresent:ifAbsent:` of `SourceFileArray` (Pharo 12 and 13, package `VM-Plugins-Primitives-Overrides-Pharo12`) and of `FilesSourcesManager` (Pharo 14 and later, package `VM-Plugins-Primitives-Overrides-Pharo14`), behind `sourceCode` and `timeStamp`, keep the buffer of the read-only copy of the sources instead of discarding it before every read (`readStreamOf:files:queue:atFileIndex:atPosition:ifPresent:ifAbsent:`), and `SourceFile>>#getPreambleAt:`, behind `timeStamp`, looks for the `$!` in the buffer instead of refilling it at every byte it moves back (`SourceFile>>#preambleFromBufferAt:`): no primitive, the same answers;
- `SHA256>>#hashStream:` (behind `SHA256 hashMessage:` and `HMAC`) and `#processBuffer:` let `primitive_sha256` of the `UtilsPlugin` (version 1.4) hash the blocks: those of a `ReadStream` on a ByteArray or a ByteString in one call, from its collection, the others one by one; the padding stays Pharo's (`processFinalBuffer:bitLength:`);
- `MatrixTransform2x3>>#isPureTranslation`: its Smalltalk code compares the cells that the `Matrix2x3Plugin` compares (Pharo's compares `a22` with 0 and `a21` with 1, so the identity is not a translation);
- `RxmBranch>>#matchAgainst:`, `RxmPredicate>>#matchAgainst:`, `RxmSubstring>>#matchAgainst:`, `RxmLookahaed>>#matchAgainst:`, `RxMatcher>>#searchStream:` and `#proceedSearchingStream:` use no primitive: the regex matcher keeps its stream position instead of copying all its markers (`currentState`) for every character and branch it tries (`RxMatcher>>#takeMarkers` says why the markers need no copy), a search reuses the empty markers of a failed position (`tryMatchAgain`), and, after 16 positions of a search, several leading characters below 256 are looked up in a map of 256 bytes (`prefixMapOf:`) by a block that `RxMatchOptimizer>>#usePrefixMap` puts in place of the one of Pharo's `prefixTester`;
- `Integer>>#gcd:` (the gcd of a LargeInteger receiver, behind the arithmetic of Fractions and `lcm:`) lets `primDigitGcd` of the `LargeIntegers` plugin compute the gcd of two Integers (Lehmer's algorithm, as Pharo's code, in C); `SmallInteger>>#gcd:` keeps Pharo's code, which is faster for SmallIntegers than a call of the primitive. On 64-bit Cog a normalized LargeInteger of 8 bytes below 2^63 in magnitude with a nonzero SmallInteger argument takes Euclid's steps after one `\\` of the receiver, and the primitive on two SmallIntegers when two steps leave operands of 9 bits or more (`gcdSmallBytes`);
- the arithmetic of dates (`Timespan>>#-`, `Date>>#addDays:`, `#addMonths:`, `DateAndTime>>#+`, `#dayMonthYearDo:` and, in Pharo 12 and 13, `DateAndTime>>#-`) is overridden by the packages `VM-Plugins-Primitives-Overrides-Dates` and those of its versions, with `VMPrimitiveDateOverrides`, which need no plugin and none of my methods but `hidden`, so that loading an older version of these packages leaves them as they are.

Each override tries its primitive first, and runs Pharo's own code, unchanged, when the VM has no such plugin, when the primitive fails or when the arguments are not ones it answers exactly: the results are the same either way. The one difference: `reSort` sorts in a stable way, so elements that are equal but not identical (`1` and `1.0`, `'a'` and `#a`) keep their order, where Pharo's quicksort may swap them.

- `VMPrimitiveOverrides hidden: true` makes every override run Pharo's code, as on a VM without the plugins (the tests compare both ways with it); `hidden: false` restores the default, for the dates too (`VMPrimitiveDateOverrides class>>#hidden:`).
- `VMPrimitiveOverrides hasTimSort`, `hasSimdUTF`, `hasPrinting`, `hasFloatPrinting`, `hasNumberParsing`, `hasSHA256` and `hasGcd` tell whether the VM has the plugins, a UtilsPlugin with the printing of integers (1.2), one with the printing of Floats and the reading of numbers (1.3), one with the blocks of SHA-256 (1.4), and a LargeIntegers plugin with `primDigitGcd` (asked once per session; the overrides of printing and reading call the primitive at once: the VM remembers a primitive it did not find, and fails it at once, though not for free; `gcd:`, whose cheapest calls take a tenth of a microsecond, asks `gcdSmallBytes`, a class variable set at load, by `hidden:` and at each start of the image, `startUp:`).

Unloading the package removes the methods it replaced and leaves their classes without them; in Pharo 15 the unload of the whole package never ends (the printing of integers calls itself once removed). Start from a fresh image to get Pharo's methods back. Removing the extension `Integer>>#gcd:` alone (`MCMethodDefinition>>#unload`) leaves the `gcd:` of a LargeInteger, and so the arithmetic of Fractions with a LargeInteger part, raising a MessageNotUnderstood until Pharo's method is back. Without `SHA256>>#hashStream:`, `SHA256 hashMessage:` and HMAC-SHA256 raise `SubclassResponsibility`.
"
Class {
	#name : 'VMPrimitiveOverrides',
	#superclass : 'Object',
	#classVars : [
		'Base64Maps',
		'GcdSmallBytes',
		'HasSHA256',
		'Hidden',
		'Plugins',
		'PluginsSession'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Support',
	#package : 'VM-Plugins-Primitives-Overrides-Support'
}

{ #category : 'base64' }
VMPrimitiveOverrides class >> base64Decode: aByteString options: options [
	"A ByteArray of the base64 aByteString, the last quad's padding optional, ASCII white space skipped, or nil"

	| answer |
	answer := self
		          primBase64Decode: aByteString
		          from: 1
		          to: aByteString size
		          options: options
		          lastChunk: 0
		          into: nil
		          at: 1.
	^ answer class == ByteArray
		  ifTrue: [ answer ]
		  ifFalse: [ nil ]
]

{ #category : 'base64' }
VMPrimitiveOverrides class >> base64Encode: aByteArray options: options lineLength: lineLength lineEnd: lineEnd [
	"A ByteString of the base64 of aByteArray, or nil"

	| answer |
	answer := self
		          primBase64Encode: aByteArray
		          from: 1
		          to: aByteArray size
		          options: options
		          lineLength: lineLength
		          lineEnd: lineEnd
		          into: nil
		          at: 1.
	^ answer class == ByteString
		  ifTrue: [ answer ]
		  ifFalse: [ nil ]
]

{ #category : 'base64' }
VMPrimitiveOverrides class >> base64MapNotIn: aString [
	"A map of ByteString class>>#findFirstInString:inSet:startingAt: that has the bytes not in aString"

	| map |
	map := ByteArray new: 256 withAll: 1.
	aString do: [ :each | map at: each asInteger + 1 put: 0 ].
	^ map
]

{ #category : 'base64' }
VMPrimitiveOverrides class >> base64Maps [
	"{ the bytes outside the standard alphabet. those outside the URL alphabet. those that are not white space }, maps of ByteString class>>#findFirstInString:inSet:startingAt:, made once (two processes that make them at once make the same)"

	^ Base64Maps ifNil: [
		  | encoder |
		  encoder := ZnBase64Encoder new.
		  Base64Maps := {
			                (self base64MapNotIn: encoder alphabet).
			                (self base64MapNotIn: (encoder beForURLEncoding; alphabet)).
			                (self base64MapNotIn: self base64WhiteSpace) } ]
]

{ #category : 'base64' }
VMPrimitiveOverrides class >> base64WhiteSpace [
	"The white space that both SimdUTF and ZnBase64Encoder skip (Character>>#isSeparator): space, tab, line feed, form feed, carriage return"

	^ String withAll: (#( 32 9 10 12 13 ) collect: [ :each | Character value: each ])
]

{ #category : 'chunks' }
VMPrimitiveOverrides class >> decodeUTF8: bytes from: start to: stop [
	"The characters of the UTF-8 bytes start to stop of bytes (a ByteArray), decoded by the SimdUTFPlugin into a ByteString when each is at most U+00FF, else a WideString, as ZnUTF8Encoder decodes them; nil when they are not valid UTF-8, or hold a U+FEFF (which ZnUTF8Encoder drops), or when the primitive fails"

	| string |
	string := self
		          primDecode: bytes
		          from: start
		          to: stop
		          flags: 0
		          wideStringClass: WideString
		          into: nil
		          at: 1.
	string isString ifFalse: [ ^ nil ].
	(string isWideString and: [ (string indexOf: (Character value: 16rFEFF)) > 0 ]) ifTrue: [ ^ nil ].
	^ string
]

{ #category : 'chunks' }
VMPrimitiveOverrides class >> nextChunkFrom: aStream [
	"The next chunk of aStream, the decorated stream of a ChunkReadStream, as ChunkReadStream>>#next (Pharo 14 and later) or #basicNextChunk (Pharo 12 and 13) reads it, read from the bytes in the buffer when aStream is a SourceFile or a ZnCharacterReadStream on a ZnBufferedReadStream with a ZnUTF8Encoder; nil, having read nothing, when it cannot answer so: Pharo's code must read the chunk then"

	self usesSimdUTF ifFalse: [ ^ nil ].
	aStream class == SourceFile ifTrue: [ ^ aStream nextChunkFromBuffer ].
	aStream class == ZnCharacterReadStream ifTrue: [ ^ aStream nextChunkFromBuffer ].
	^ nil
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primDecode: bytes from: start to: stop flags: flags wideStringClass: wideClass into: destOrNil at: index [
	"A new ByteString or wideClass instance, the characters written into destOrNil, a status word (a negative SmallInteger), or nil when the primitive failed (the SimdUTFPlugin of pharo-vm, docs/SimdUTF.md)"

	<primitive: 'primitiveDecode' module: 'SimdUTFPlugin' error: ec>
	^ nil
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> hasFloatPrinting [
	"Whether the VM has a UtilsPlugin with primitive_printfloat (version 1.3 or later)"

	^ self plugin: #floatPrinting
]

{ #category : 'switch' }
VMPrimitiveOverrides class >> gcdSmallBytes [
	"Sent by Integer>>#gcd: before its primitive. nil: Pharo's code must run (hidden, or a VM whose LargeIntegers plugin has no primDigitGcd, whose failing call would cost more than the gcd of small operands). Else the byte count of the normalized receivers below 2^63 in magnitude that, with a nonzero SmallInteger argument, take Euclid's steps of SmallInteger>>#gcd: after one \\ of the receiver, and the primitive on two SmallIntegers when two steps leave operands of 9 bits or more: 8 on 64-bit Cog, whose JIT computes that \\ on 64-bit integers and the steps faster than the call of the primitive, and where that call on two SmallIntegers costs less than a step of Pharo's code and its setup (per call, Pharo's code / the override: ((2 raisedTo: 63) - 1) gcd: (2 raisedTo: 31) 170 / 106 ns; random 8-bit arguments 232 / 163, 59-bit ones 710 / 255; a gcd of 40 bits that ends Euclid one step after the two, x = q a + 2 r with a = 3 r, 181 / 150), 0 elsewhere (the interpreter of the WebAssembly VM gains with the primitive on every shape, the steps there only on the shortest Euclids; 32-bit Cog, not measured, calls the primitive). A class variable, which #updateGcd sets: a session check, as in #plugins, would cost a tenth of the cheapest gcd:"

	^ GcdSmallBytes
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> hasGcd [
	"Whether the VM's LargeIntegers plugin has primDigitGcd"

	^ self plugin: #gcd
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> hasNumberParsing [
	"Whether the VM has a UtilsPlugin with primitive_parsenumber (version 1.3 or later)"

	^ self plugin: #numberParsing
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> hasPrinting [
	"Whether the VM has a UtilsPlugin with primitive_printinteger (version 1.2 or later)"

	^ self plugin: #printing
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> hasSHA256 [
	"Whether the VM has a UtilsPlugin with primitive_sha256 (version 1.4 or later). The overrides of SHA256 ask it for every block: the answer of this session is kept in a class variable, which costs less than a lookup in plugins (on a VM without the primitive, Pharo's code would otherwise get slower); nil, in a session of the image older than the cache or one in which an older version of this package filled the cache, asks the VM again"

	PluginsSession == Smalltalk session ifTrue: [ HasSHA256 ifNotNil: [ :answer | ^ answer ] ].
	PluginsSession := nil.
	self plugins.
	^ HasSHA256
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> hasSimdUTF [
	"Whether the VM has the SimdUTFPlugin"

	^ self plugin: #SimdUTFPlugin
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> hasTimSort [
	"Whether the VM has the TimSortPlugin"

	^ self plugin: #TimSortPlugin
]

{ #category : 'loading' }
VMPrimitiveOverrides class >> forgetPharo13Package [
	"Sent after a load (BaselineOfVMPluginsPrimitives>>#overridesPostLoad). An earlier version of these packages had VM-Plugins-Primitives-Overrides-Pharo13, loaded in Pharo 13 and later, with the override of ChunkReadStream>>#next of Pharo 14 and later, which in Pharo 13 reads chunks otherwise than Pharo (no ]lang[ tags). In Pharo 14 and later that override is now in VM-Plugins-Primitives-Overrides-Pharo14, which takes the method over when it loads. In Pharo 12 and 13 the override is #basicNextChunk, in VM-Plugins-Primitives-Overrides-Pharo12, and ChunkReadStream>>#next still held by the old package is compiled again from Pharo's source (#pharo12ChunkNextSource, the same in Pharo 12 and 13), in Pharo's protocol. The old package, once it holds nothing, is removed (#removeFromSystem of the package unregisters its Monticello working copy too)"

	| name package |
	name := 'VM-Plugins-Primitives-Overrides-Pharo13'.
	package := PackageOrganizer default packageNamed: name ifAbsent: [ ^ self ].
	(SystemVersion current major <= 13 and: [ (ChunkReadStream >> #next) package == package ]) ifTrue: [
		ChunkReadStream compile: self pharo12ChunkNextSource classified: #decorated ].
	(package methods isEmpty and: [ package definedClasses isEmpty ]) ifFalse: [ ^ self ].
	package removeFromSystem
]

{ #category : 'loading' }
VMPrimitiveOverrides class >> pharo12ChunkNextSource [
	"The source of ChunkReadStream>>#next in Pharo 12 and 13 (package System-Sources, protocol decorated), byte for byte (#forgetPharo13Package)"

	^ 'next' , String cr , String cr , '    ^ self parseLangTagFor: self basicNextChunk'
]

{ #category : 'sources' }
VMPrimitiveOverrides class >> readStreamOf: aSourcesManager files: files queue: queue atFileIndex: index atPosition: position ifPresent: presentBlock ifAbsent: absentBlock [
	"What readStreamAtFileIndex:atPosition:ifPresent:ifAbsent: of aSourcesManager (a SourceFileArray in Pharo 12 and 13, a FilesSourcesManager in Pharo 14 and later) answers, files and queue being its instance variables files and readOnlyQueue: Pharo's steps, in Pharo's order, but one. The buffer of the read-only stream is kept, when position lies in it, instead of discarded before the stream moves to position (SourceFile>>#positionKeepingBuffer:, which does both). When position lies outside it, the buffer is discarded, as before. When it lies inside, the buffer holds the bytes that the file had there when the buffer was filled: the sources managers never write the .sources file, and write the .changes file only at its end (SourceFile>>#setToEnd before each write, the writer's buffer flushed whole), so those bytes are still the file's. The file stream under the buffer is then set again to its own position, so that it forgets an end of the file met before (libc's end-of-file flag, which BinaryFileStream>>#atEnd reports until the next seek): reads past the end of the buffer then see what was appended since. A condensed or moved file is a new file, and SourceFileArray>>#ensureOpen (FilesSourcesManager>>#closeSourceFiles) closes the read-only copies of the old one"

	| rofa stream file result |
	rofa := queue nextOrNil ifNil: [ aSourcesManager createReadOnlyFiles ].
	rofa ifNil: [ ^ absentBlock value ].
	stream := rofa at: index.
	stream ifNil: [ ^ absentBlock value ].
	file := files at: index.
	position > file size ifTrue: [
		aSourcesManager finishedReading: rofa from: queue.
		^ absentBlock value ].
	"the writer's buffer flushed when it holds bytes at position or after it"
	file ensureWrittenPosition: position.
	stream positionKeepingBuffer: position.
	result := presentBlock value: stream.
	aSourcesManager finishedReading: rofa from: queue.
	^ result
]

{ #category : 'switch' }
VMPrimitiveOverrides class >> hidden [
	"Sent by every override, before its primitive (true only when set: printString depends on it)"

	^ Hidden == true
]

{ #category : 'switch' }
VMPrimitiveOverrides class >> hidden: aBoolean [
	"true: every override runs Pharo's code, as on a VM without the plugins. The overrides of dates read their own copy of the switch, the global variable VMPrimitiveDateOverridesActive, set here through VMPrimitiveDateOverrides class>>#hidden: when their package VM-Plugins-Primitives-Overrides-Dates-Support is loaded"

	Hidden := aBoolean.
	Smalltalk globals at: #VMPrimitiveDateOverrides ifPresent: [ :dates | dates hidden: aBoolean ].
	self updateGcd
]

{ #category : 'class initialization' }
VMPrimitiveOverrides class >> initialize [

	Hidden := false.
	Base64Maps := nil.
	PluginsSession := nil.
	self updateGcd.
	SessionManager default registerUserClassNamed: self name
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> plugin: aSymbol [
	"The answer of plugins at aSymbol; when the cache of this session lacks aSymbol (an older version of this package filled it, and a newer one was loaded in the same session), the VM is asked again"

	^ self plugins at: aSymbol ifAbsent: [
		  PluginsSession := nil.
		  self plugins at: aSymbol ifAbsent: [ false ] ]
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> plugins [
	"Which of the plugins the VM has, asked once per session: the name of a missing plugin's module would be looked up again by every call of its primitives"

	PluginsSession == Smalltalk session ifFalse: [
		Plugins := Dictionary new
			           at: #TimSortPlugin put: self primTimSortInfo notNil;
			           at: #SimdUTFPlugin put: self primSimdUTFInfo notNil;
			           at: #printing put: (0 primPrintBase: 10 length: 0 mode: 0) = '0';
			           at: #floatPrinting put: (1.5 primPrintMode: 1) = '1.5';
			           at: #numberParsing put: ('1.5' readStream primNextNumberMode: 0 maxExponent: 0) = 1.5;
			           at: #gcd put: (12 primDigitGcd: 18) = 6;
			           at: #sha256 put: (self primSHA256: (WordArray new: 8) bytes: ByteArray new from: 1 to: 0) notNil;
			           yourself.
		HasSHA256 := Plugins at: #sha256.
		PluginsSession := Smalltalk session ].
	^ Plugins
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primBase64Decode: source from: start to: stop options: options lastChunk: mode into: destOrNil at: index [
	"A new ByteArray, the bytes written into destOrNil, a status word (an Integer), or nil when the primitive failed (the SimdUTFPlugin of pharo-vm, docs/SimdUTF.md)"

	<primitive: 'primitiveBase64Decode' module: 'SimdUTFPlugin' error: ec>
	^ nil
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primBase64Encode: bytes from: start to: stop options: options lineLength: lineLength lineEnd: lineEnd into: destOrNil at: index [
	"A new ByteString, the characters written into destOrNil, a status word (an Integer), or nil when the primitive failed (the SimdUTFPlugin of pharo-vm, docs/SimdUTF.md)"

	<primitive: 'primitiveBase64Encode' module: 'SimdUTFPlugin' error: ec>
	^ nil
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primSHA256: state bytes: bytes from: start to: stop [
	"state, a WordArray of 8 (the hash values H0 to H7 of SHA-256), updated by the compression function on the bytes start to stop of bytes (an object of bytes, read-only or not), (stop - start + 1) / 64 blocks of 64; or nil, state unchanged, when the primitive failed: another state, a read-only one, a range that is not whole blocks in bytes, or a VM whose UtilsPlugin is older than 1.4 (pharo-vm, docs/UtilsPlugin.md)"

	<primitive: 'primitive_sha256' module: 'UtilsPlugin'>
	^ nil
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primSimdUTFInfo [
	"An Array describing the SimdUTFPlugin, or nil without it"

	<primitive: 'primitiveInfo' module: 'SimdUTFPlugin' error: ec>
	^ nil
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primSortObjects: anArray from: start to: stop descending: aBoolean stringClasses: classes [
	"anArray, its elements start to stop sorted in place, or nil when the primitive failed (the TimSortPlugin of pharo-vm, docs/TimSort.md): the elements must be all numbers (SmallIntegers, Floats but NaN, LargeIntegers, compared exactly) or all strings of the classes of classes (compared by code point)"

	<primitive: 'primitiveSortObjects' module: 'TimSortPlugin' error: ec>
	^ nil
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primTimSortInfo [
	"An Array describing the TimSortPlugin, or nil without it"

	<primitive: 'primitiveInfo' module: 'TimSortPlugin' error: ec>
	^ nil
]

{ #category : 'system startup' }
VMPrimitiveOverrides class >> startUp: isImageStarting [
	"The image may start on another VM: #gcdSmallBytes again"

	self updateGcd
]

{ #category : 'reading' }
VMPrimitiveOverrides class >> readNumber: aStringOrStream mode: mode [
	"The number at the start of aStringOrStream, a ByteString or a ReadStream (exactly) on one, as NumberParser reads it (mode 0, nextNumber with the setting maxExponent; mode 1, nextIntegerBase: 10), the stream left after it, when the UtilsPlugin reads it (ReadStream>>#primNextNumberMode:maxExponent:); else nil, the stream unchanged"

	| class |
	class := aStringOrStream class.
	class == ByteString ifTrue: [ ^ aStringOrStream readStream primNextNumberMode: mode maxExponent: NumberParser maxExponent ].
	class == ReadStream ifTrue: [ ^ aStringOrStream primNextNumberMode: mode maxExponent: NumberParser maxExponent ].
	^ nil
]

{ #category : 'sorting' }
VMPrimitiveOverrides class >> sort: anArray from: start to: stop [
	"Whether the elements start to stop of anArray (exactly an Array) are now sorted by <=, stably, by the TimSortPlugin; false when the VM has none, or when the primitive does not take them (other elements, a read-only Array): Pharo's code must sort them then"

	^ (self usesTimSort and: [
		   (self
			    primSortObjects: anArray
			    from: start
			    to: stop
			    descending: false
			    stringClasses: self stringClasses) notNil ])
]

{ #category : 'sorting' }
VMPrimitiveOverrides class >> stringClasses [
	"The classes whose instances the TimSortPlugin compares by code point, as String>>#<= does: exactly these, not their subclasses, which may compare otherwise"

	^ {
		  ByteString.
		  ByteSymbol.
		  WideString.
		  WideSymbol }
]

{ #category : 'class initialization' }
VMPrimitiveOverrides class >> unload [

	SessionManager default unregisterClassNamed: self name
]

{ #category : 'switch' }
VMPrimitiveOverrides class >> updateGcd [
	"Set #gcdSmallBytes from the switch, the VM's plugin and its JIT"

	GcdSmallBytes := (self hidden not and: [ self hasGcd ])
		                 ifTrue: [
			                 (Smalltalk vm isRunningCogit and: [ Smalltalk wordSize = 8 ])
				                 ifTrue: [ 8 ]
				                 ifFalse: [ 0 ] ]
		                 ifFalse: [ nil ]
]

{ #category : 'switch' }
VMPrimitiveOverrides class >> usesSHA256 [
	"Sent for every block of SHA-256: Hidden is read here, not by a send of hidden"

	^ Hidden ~~ true and: [ self hasSHA256 ]
]

{ #category : 'switch' }
VMPrimitiveOverrides class >> usesSimdUTF [

	^ self hidden not and: [ self hasSimdUTF ]
]

{ #category : 'switch' }
VMPrimitiveOverrides class >> usesTimSort [

	^ self hidden not and: [ self hasTimSort ]
]
