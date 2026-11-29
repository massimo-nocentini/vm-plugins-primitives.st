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
- `Behavior>>#canUnderstand:` (behind `respondsTo:`) and the selection of `SystemNavigation>>#allImplementorsOf:` read the method dictionaries with `primitive_canunderstand` and `primitive_implementors` of the `UtilsPlugin` (version 1.4), as Pharo's code reads them (`methodDict`, `includesKey:`, `at:ifPresent:`, `scanFor:`). They read a behavior's slots `superclass` and `methodDict` only when the VM's lookup of the messages that Pharo's code sends to it (`classAndMethodFor:do:ifAbsent:`, `withAllSuperclassesDo:`, `superclass`, `compiledMethodAt:ifPresent:`, `methodDict`; `includesSelector:`, `methodDict`, `>>`, `compiledMethodAt:`) from its class reaches the methods `Behavior` had when the package was loaded, the lookup of the messages sent to the dictionaries from `MethodDictionary` reaches those it had, and the lookup of `basicIdentityHash` from the selector's class reaches `ProtoObject`'s (`lookupChecks`, `implementorsChecks`, `resetLookup`; dropped when those methods change: `verifyLookup`, `lookupFailed:`). `allImplementorsOf:` runs the loop of `select:thenCollect:` (`OrderedCollection>>#implementorsOf:checks:`): the behaviors that the primitive does not read are sent `includesSelector:` in their turn, and the primitive goes on after them; below `implementorsMinimum` behaviors, or when `OrderedCollection>>#select:thenCollect:` is no longer the method found at the load (`implementorsLoop`), Pharo's expression runs; a behavior for which the primitive of `canUnderstand:` answers 1 (a class side that overrides one of those messages) runs Pharo's code at its next calls without the primitive (`lookupFallbacks`: the first one, then a table of 1,024 slots searched from their identity hash, which `behaviorHashOf:` reads without sending them a message; on Cog `ProtoObject` is treated so too, `lookupRoot`, and the first one goes into the slots); a method of the checks recompiled to the same code (the same class, selector, header, bytecodes and literals, blocks among them compared by their code: `lookupMethod:sameAs:`) takes the place of the one it replaces (`verifyLookup`), so the checks hold again;
- `MatrixTransform2x3>>#isPureTranslation`: its Smalltalk code compares the cells that the `Matrix2x3Plugin` compares (Pharo's compares `a22` with 0 and `a21` with 1, so the identity is not a translation);
- `RxmBranch>>#matchAgainst:`, `RxmPredicate>>#matchAgainst:`, `RxmSubstring>>#matchAgainst:`, `RxmLookahaed>>#matchAgainst:`, `RxMatcher>>#searchStream:` and `#proceedSearchingStream:` use no primitive: the regex matcher keeps its stream position instead of copying all its markers (`currentState`) for every character and branch it tries (`RxMatcher>>#takeMarkers` says why the markers need no copy), a search reuses the empty markers of a failed position (`tryMatchAgain`), and, after 16 positions of a search, several leading characters below 256 are looked up in a map of 256 bytes (`prefixMapOf:`) by a block that `RxMatchOptimizer>>#usePrefixMap` puts in place of the one of Pharo's `prefixTester`;
- `Integer>>#gcd:` (the gcd of a LargeInteger receiver, behind the arithmetic of Fractions and `lcm:`) lets `primDigitGcd` of the `LargeIntegers` plugin compute the gcd of two Integers (Lehmer's algorithm, as Pharo's code, in C); `SmallInteger>>#gcd:` keeps Pharo's code, which is faster for SmallIntegers than a call of the primitive. On 64-bit Cog a normalized LargeInteger of 8 bytes below 2^63 in magnitude with a nonzero SmallInteger argument takes Euclid's steps after one `\\` of the receiver, and the primitive on two SmallIntegers when two steps leave operands of 9 bits or more (`gcdSmallBytes`);
- `PackageOrganizer>>#packageMatchingExtensionName:` (behind `CategoryConverter` and the reading of class definitions by Monticello, `packageForProtocol:`, `ensurePackageMatching:`) looks the name up in an index of the names of the packages, their characters mapped through `CaseInsensitiveOrder` as Pharo's comparisons map them (`packageIndexFor:`), instead of comparing the name with every package twice; the index is dropped when `PackageOrganizer>>#basicRegisterPackage:`, `#basicUnregisterPackage:` or `Package>>#name:` (of a registered package) is sent, or when the dictionary of the packages or its size is not the one it was built from, and built again at the second lookup after that. Pharo's code answers when two names map to the same characters (it answers the first one it meets), when a key is not the name of its package, and for names that are not ByteStrings or ByteSymbols;
- the arithmetic of dates (`Timespan>>#-`, `Date>>#addDays:`, `#addMonths:`, `DateAndTime>>#+`, `#dayMonthYearDo:` and, in Pharo 12 and 13, `DateAndTime>>#-`) is overridden by the packages `VM-Plugins-Primitives-Overrides-Dates` and those of its versions, with `VMPrimitiveDateOverrides`, which need no plugin and none of my methods but `hidden`, so that loading an older version of these packages leaves them as they are.

Each override tries its primitive first, and runs Pharo's own code, unchanged, when the VM has no such plugin, when the primitive fails or when the arguments are not ones it answers exactly: the results are the same either way. The one difference: `reSort` sorts in a stable way, so elements that are equal but not identical (`1` and `1.0`, `'a'` and `#a`) keep their order, where Pharo's quicksort may swap them.

- `VMPrimitiveOverrides hidden: true` makes every override run Pharo's code, as on a VM without the plugins (the tests compare both ways with it); `hidden: false` restores the default, for the dates too (`VMPrimitiveDateOverrides class>>#hidden:`).
- `VMPrimitiveOverrides hasTimSort`, `hasSimdUTF`, `hasPrinting`, `hasFloatPrinting`, `hasNumberParsing`, `hasSHA256`, `hasLookup` and `hasGcd` tell whether the VM has the plugins, a UtilsPlugin with the printing of integers (1.2), one with the printing of Floats and the reading of numbers (1.3), one with the blocks of SHA-256 and the lookups in method dictionaries (1.4), and a LargeIntegers plugin with `primDigitGcd` (asked once per session; the overrides of printing and reading call the primitive at once: the VM remembers a primitive it did not find, and fails it at once, though not for free; `gcd:`, whose cheapest calls take a tenth of a microsecond, asks `gcdSmallBytes`, a class variable set at load, by `hidden:` and at each start of the image, `startUp:`; `canUnderstand:` calls its primitive only when `lookupChecks`, set when the image starts, is not nil).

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
		'ImplementorsChecks',
		'ImplementorsLoop',
		'ImplementorsMinimum',
		'LookupChecks',
		'LookupClasses',
		'LookupFallback',
		'LookupFallbacks',
		'LookupMethods',
		'LookupRoot',
		'LookupSelectors',
		'LookupVerified',
		'PackageIndex',
		'PackageIndexPackages',
		'PackageIndexTable',
		'PackageIndexTally',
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

{ #category : 'lookup' }
VMPrimitiveOverrides class >> checksOf: behaviorSelectors dictionary: dictionarySelectors [
	"The checks of primCanUnderstand:in:checks: and primImplementorsOf:in:from:to:checks:, { MethodDictionary. Behavior. behaviorPairs. dictionaryPairs. selectorPairs }, for the methods that the lookups of behaviorSelectors from Behavior, of dictionarySelectors from MethodDictionary, and of basicIdentityHash (which MethodDictionary>>#scanFor: sends to the selector) from ByteSymbol find now; nil when one finds none"

	| pairs |
	pairs := [ :class :selectors |
	         Array new: selectors size * 2 streamContents: [ :stream |
		         selectors do: [ :each |
			         stream
				         nextPut: each;
				         nextPut: ((class lookupSelector: each) ifNil: [ ^ nil ]) ] ] ].
	^ {
		  MethodDictionary.
		  Behavior.
		  (pairs value: Behavior value: behaviorSelectors).
		  (pairs value: MethodDictionary value: dictionarySelectors).
		  (pairs value: ByteSymbol value: #( #basicIdentityHash )) }
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> currentLookupMethods [
	"The checks of Behavior>>#canUnderstand: and of SystemNavigation>>#allImplementorsOf:, from the methods of Behavior, MethodDictionary and ByteSymbol as they are now: the messages that Pharo's code of each sends to the behaviors, then to their method dictionaries, then to the selector"

	^ {
		  (self
			   checksOf: #( #classAndMethodFor:do:ifAbsent: #withAllSuperclassesDo: #superclass #compiledMethodAt:ifPresent: #methodDict )
			   dictionary: #( #at:ifPresent: #findElementOrNil: #scanFor: #basicAt: )).
		  (self
			   checksOf: #( #includesSelector: #methodDict #>> #compiledMethodAt: )
			   dictionary: #( #includesKey: #scanFor: #basicAt: #at: #at:ifAbsent: #findElementOrNil: )) }
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> implementorsChecks [
	"The checks that implementorsOf:in:checks: passes to its primitive, or nil when SystemNavigation>>#allImplementorsOf: runs Pharo's code: when hidden, on a VM without a UtilsPlugin of version 1.4, or when the methods they name are no longer those of the image (verifyLookup, lookupFailed:)"

	^ ImplementorsChecks
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> implementorsMinimum [
	"The smallest number of behaviors for which implementorsOf:in:checks: calls the primitive: for fewer, the fixed cost of a call is more than the sends of Pharo's code (on Cog, whose sends are cheaper, more behaviors)"

	^ ImplementorsMinimum ifNil: [ self implementorsMinimumOfThisVM ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> implementorsMinimumOfThisVM [
	"implementorsMinimum on this VM: on Cog, whose sends are cheaper, more behaviors"

	^ Smalltalk vm isRunningCogit ifTrue: [ 48 ] ifFalse: [ 12 ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> implementorsOf: aSelector in: behaviors checks: checks [
	"What behaviors select: [ :class | class includesSelector: aSelector ] thenCollect: [ :class | class >> aSelector ] answers (SystemNavigation>>#allImplementorsOf:), sending the elements the same messages in the same order: through the primitive (OrderedCollection>>#implementorsOf:checks:) when behaviors is an OrderedCollection of at least implementorsMinimum elements whose select:thenCollect: is still the method that OrderedCollection>>#implementorsOf:checks: stands for (implementorsLoop: the one in OrderedCollection's own dictionary, which the lookup from that class finds first), else by that very expression. ImplementorsMinimum is read once, and nil (never assigned so by updateLookup) is the expression's"

	(behaviors class == OrderedCollection and: [
		 behaviors size >= (ImplementorsMinimum ifNil: [ SmallInteger maxVal ]) and: [
			 (OrderedCollection methodDict at: #select:thenCollect: ifAbsent: nil) == ImplementorsLoop ] ]) ifTrue: [
		^ behaviors implementorsOf: aSelector checks: checks ].
	^ behaviors
		  select: [ :class | class includesSelector: aSelector ]
		  thenCollect: [ :class | class >> aSelector ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> implementorsLoop [
	"The method that OrderedCollection>>#implementorsOf:checks: stands for: OrderedCollection>>#select:thenCollect: as resetLookup found it. When OrderedCollection's dictionary has another method for select:thenCollect: (changed, recompiled or instrumented), or none, implementorsOf:in:checks: sends select:thenCollect:, as Pharo's code does"

	^ ImplementorsLoop
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupAnswer: anInteger for: aBehavior checks: checks [
	"Sent by Behavior>>#canUnderstand: when its primitive answered a SmallInteger: 0, the checks hold for no behavior (lookupFailed:); 1, they do not hold for aBehavior (a class side that overrides a message of the checks, a chain of more than 64 lookups...), whatever the selector: aBehavior is kept, and lookupChecksFor: answers nil for it, so that its next calls run Pharo's code without calling the primitive. The first behavior that gets the answer is kept in LookupFallback (unless it holds lookupRoot), until updateLookup, an announced change of a method of a selector of the checks or the removal of a class (classRemoved:) forgets it; the next ones in LookupFallbacks, a WeakArray of 1024 made for the second one, in the first free slot of the 8 from the slot of its hash on (lookupFallbackSlotOf:, the slot after the last being the first), or in the slot of its hash when the 8 are taken, each until updateLookup forgets them (or the garbage collector a behavior no longer referenced). Another process may make the WeakArray meanwhile: a behavior put into the one it drops gets the answer 1 once more. No message is sent to aBehavior (behaviorHashOf:)"

	| fallbacks index |
	anInteger == 0 ifTrue: [ ^ self lookupFailed: checks ].
	LookupFallback ifNil: [ ^ LookupFallback := aBehavior ].
	fallbacks := LookupFallbacks ifNil: [ LookupFallbacks := WeakArray new: 1024 ].
	index := self lookupFallbackSlotOf: aBehavior.
	8 timesRepeat: [
		((fallbacks at: index) == nil or: [ (fallbacks at: index) == aBehavior ]) ifTrue: [ ^ fallbacks at: index put: aBehavior ].
		index := (index bitAnd: 1023) + 1 ].
	fallbacks at: (self lookupFallbackSlotOf: aBehavior) put: aBehavior
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupFallbackSlotOf: aBehavior [
	"The index of the slot of LookupFallbacks where the search for aBehavior starts, from its identity hash (behaviorHashOf:): 1 to 1024 (lookupChecksFor: computes it in place). The hash of a class is its index in the VM's table of classes: two classes start from the same slot when their indexes differ by a multiple of 1024 (the classes made one after another have indexes one or two apart, the metaclasses taking the others), and the second one then takes the next free slot"

	^ ((self behaviorHashOf: aBehavior) bitAnd: 1023) + 1
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupChecksFor: aBehavior [
	"Sent by Behavior>>#canUnderstand: before its primitive: lookupChecks, or nil for a behavior for which the primitive answered that the checks do not hold, while it is kept (lookupAnswer:for:checks:): in LookupFallback, or in LookupFallbacks, which is nil until a second behavior is kept, so that one kept behavior costs the other calls one comparison only (on Cog, where LookupFallback holds lookupRoot, a probe of the slots), in one of the 8 slots from the slot of its hash on (lookupFallbackSlotOf:, computed here in place) before a free one; and nil for lookupRoot, which LookupFallback holds while no other behavior is there. LookupFallbacks is read once: updateLookup may set it to nil meanwhile. No message is sent to aBehavior: its class side may override them (behaviorHashOf:)"

	| fallbacks index entry |
	aBehavior == LookupFallback ifTrue: [ ^ nil ].
	fallbacks := LookupFallbacks.
	fallbacks ifNil: [ ^ LookupChecks ].
	index := ((self behaviorHashOf: aBehavior) bitAnd: 1023) + 1.
	1 to: 8 do: [ :probe |
		entry := fallbacks at: index.
		entry == aBehavior ifTrue: [ ^ nil ].
		entry == nil ifTrue: [ ^ LookupChecks ].
		index := (index bitAnd: 1023) + 1 ].
	^ LookupChecks
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> behaviorHashOf: aBehavior [
	"The identity hash of aBehavior, as Behavior>>#basicIdentityHash answers it (its index in the VM's table of classes, entering it there if it is in none yet), from primitive 175 without sending a message to aBehavior, whose class side may override basicIdentityHash; 0 when the primitive fails (the table of classes cannot grow). Primitive 75 must not be used: it would give a behavior without an index a hash that is not one"

	<primitive: 175>
	^ 0
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupRoot [
	"ProtoObject on Cog, else nil (updateLookup): a behavior for which canUnderstand: runs Pharo's code without calling the primitive, as for a kept one, without being one of lookupFallbacks. Pharo's code for ProtoObject reads one method dictionary, and on Cog it takes less time than the call of the primitive (Pharo 15, 300,000 ProtoObject canUnderstand: #zork: 32 ms, 46 through the primitive; in node 141 ms with Pharo's code, 111 through the primitive, so there it is nil). LookupFallback holds it while no behavior is kept, and the first kept behavior then goes into the slots of LookupFallbacks, which the other calls then probe"

	^ LookupRoot
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupFallbacks [
	"The behaviors for which primCanUnderstand:in:checks: answered 1 and that canUnderstand: keeps (lookupAnswer:for:checks:): the first one, then those of LookupFallbacks in the order of the slots; lookupRoot is not one of them"

	| root |
	root := LookupRoot.
	^ ((Array with: LookupFallback) , (Array withAll: (LookupFallbacks ifNil: [ #(  ) ]))) select: [ :each | each notNil and: [ each ~~ root ] ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupChecks [
	"The checks of primCanUnderstand:in:checks: (lookupChecksFor:), or nil when Pharo's code runs: when hidden, on a VM without a UtilsPlugin of version 1.4, or when the methods they name are no longer those of the image (verifyLookup, lookupFailed:)"

	^ LookupChecks
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupFailed: checks [
	"Sent when a primitive answered 0 for checks: the methods they name are no longer those that the lookups from Behavior or from MethodDictionary find (a method changed without an announcement: a MetaLink, a breakpoint, a basic change of a dictionary). Pharo's code then runs without calling the primitive, until verifyLookup finds the methods again"

	LookupVerified := LookupVerified collect: [ :each | each == checks ifFalse: [ each ] ].
	self updateLookup
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupHolds: checks [
	"Whether the lookups of the messages of checks still find the methods they name (checksOf:dictionary:)"

	^ checks notNil and: [
		  { Behavior. MethodDictionary. ByteSymbol } with: (checks last: 3) do: [ :class :pairs |
			  pairs pairsDo: [ :selector :method | (class lookupSelector: selector) == method ifFalse: [ ^ false ] ] ].
		  true ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupSelectors [
	"The selectors whose methods the checks name: a change of a method of one of them makes verifyLookup run"

	^ LookupSelectors ifNil: [ #(  ) ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupClasses [
	"The classes whose methods the lookups of the checks from Behavior, MethodDictionary and ByteSymbol go through (those and their superclasses): only a change of a method of theirs makes verifyLookup run"

	^ LookupClasses ifNil: [ #(  ) ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> methodChanged: aMethodAnnouncement [
	"A method was added, changed or removed (SystemAnnouncer): if its selector is one of the checks, the behaviors of lookupFallbacks are forgotten (their class sides may have changed), and if its class is one of lookupClasses, the checks are verified again; a change of OrderedCollection>>#select:thenCollect: is verified too (implementorsLoop). A change of one of the methods of PackageOrganizer or Package that drop the index of the names of packages drops it (packageIndexHookSelectors)"

	"the index of the names of packages: packageIndexHookSelectors and flushPackageIndex written out, so that this method sends no method that a newer version of this package adds after it while it loads"
	((#( #basicRegisterPackage: #basicUnregisterPackage: #name: ) includes: aMethodAnnouncement selector) and: [ aMethodAnnouncement methodClass == PackageOrganizer or: [ aMethodAnnouncement methodClass == Package ] ]) ifTrue: [
		PackageIndexPackages := nil.
		PackageIndex := nil ].
	(aMethodAnnouncement selector == #select:thenCollect: and: [ aMethodAnnouncement methodClass == OrderedCollection ]) ifTrue: [
		^ self verifyLookup ].
	(self lookupSelectors includes: aMethodAnnouncement selector) ifFalse: [ ^ self ].
	LookupFallback := LookupRoot.
	LookupFallbacks := nil.
	(self lookupClasses includes: aMethodAnnouncement methodClass) ifTrue: [ self verifyLookup ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> classRemoved: aClassRemoved [
	"A class was removed from the system (SystemAnnouncer): the first behavior of lookupFallbacks, which LookupFallback holds strongly, is forgotten, so that the package does not keep a removed class alive (those of the slots are held weakly)"

	LookupFallback := LookupRoot
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> resetLookup [
	"Takes the methods of Behavior, MethodDictionary and ByteSymbol that the primitives of canUnderstand: and allImplementorsOf: stand for, as they are now, as Pharo's (sent when the package is loaded): when one of them changes later, the overrides run Pharo's code until the method is back, or one with the same code takes its place (verifyLookup), or this is sent again"

	| selectors |
	LookupMethods := self currentLookupMethods.
	ImplementorsLoop := OrderedCollection compiledMethodAt: #select:thenCollect: ifAbsent: nil.
	selectors := IdentitySet new.
	LookupMethods do: [ :checks |
		checks ifNotNil: [ (checks last: 3) do: [ :pairs | pairs pairsDo: [ :selector :method | selectors add: selector ] ] ] ].
	LookupSelectors := selectors.
	LookupClasses := (Behavior withAllSuperclasses , MethodDictionary withAllSuperclasses , ByteSymbol withAllSuperclasses) asIdentitySet.
	self verifyLookup
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> updateLookup [
	"Sets lookupChecks and implementorsChecks: the checks taken by resetLookup that verifyLookup found to hold, or nil when hidden or on a VM without a UtilsPlugin of version 1.4; implementorsMinimum, for this VM, in one assignment (another process may read it meanwhile), and lookupRoot; and forgets lookupFallbacks"

	| use minimum root |
	use := Hidden ~~ true and: [ LookupVerified notNil and: [ self hasLookup ] ].
	minimum := self implementorsMinimumOfThisVM.
	ImplementorsMinimum := minimum.
	root := Smalltalk vm isRunningCogit ifTrue: [ ProtoObject ].
	LookupRoot := root.
	LookupFallback := root.
	LookupFallbacks := nil.
	LookupChecks := use ifTrue: [ LookupVerified first ].
	ImplementorsChecks := use ifTrue: [ LookupVerified last ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> verifyLookup [
	"Keeps the checks taken by resetLookup whose methods the lookups still find (lookupHolds:), and those for which the lookups find methods with the same code (lookupChecks:sameAs:, as after a recompile of the same source): the checks of those methods take their place. The same for implementorsLoop. Then updateLookup. Sent when the image starts and when a method of one of their selectors changes"

	| methods current loop |
	methods := LookupMethods ifNil: [ #( nil nil ) ].
	current := nil.
	LookupVerified := (1 to: methods size) collect: [ :index |
		                  | checks |
		                  checks := methods at: index.
		                  (self lookupHolds: checks)
			                  ifTrue: [ checks ]
			                  ifFalse: [
				                  checks ifNotNil: [
					                  current ifNil: [ current := self currentLookupMethods ].
					                  (self lookupChecks: (current at: index) sameAs: checks) ifTrue: [
						                  methods at: index put: (current at: index).
						                  current at: index ] ] ] ].
	loop := OrderedCollection compiledMethodAt: #select:thenCollect: ifAbsent: nil.
	(loop ~~ ImplementorsLoop and: [ self lookupMethod: loop sameAs: ImplementorsLoop ]) ifTrue: [ ImplementorsLoop := loop ].
	self updateLookup
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupChecks: newChecks sameAs: checks [
	"Whether newChecks (currentLookupMethods) name the classes of checks and, for the same selectors in the same order, the methods of checks or methods with the same code (lookupMethod:sameAs:)"

	(newChecks isNil or: [ checks isNil ]) ifTrue: [ ^ false ].
	newChecks size = checks size ifFalse: [ ^ false ].
	1 to: 2 do: [ :index | (newChecks at: index) == (checks at: index) ifFalse: [ ^ false ] ].
	3 to: checks size do: [ :index |
		| pairs newPairs |
		pairs := checks at: index.
		newPairs := newChecks at: index.
		pairs size = newPairs size ifFalse: [ ^ false ].
		1 to: pairs size by: 2 do: [ :at |
			(newPairs at: at) == (pairs at: at) ifFalse: [ ^ false ].
			(self lookupMethod: (newPairs at: at + 1) sameAs: (pairs at: at + 1)) ifFalse: [ ^ false ] ] ].
	^ true
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupMethod: aMethod sameAs: anotherMethod [
	"Whether aMethod is anotherMethod, or a CompiledMethod of the same class and selector with the same code (lookupCode:sameAs:): what a recompile of the same source gives, which runs the same code. A method instrumented by a MetaLink or a breakpoint has other bytecodes or another class"

	aMethod == anotherMethod ifTrue: [ ^ true ].
	(aMethod isNil or: [ anotherMethod isNil ]) ifTrue: [ ^ false ].
	^ aMethod class == CompiledMethod and: [
		  anotherMethod class == CompiledMethod and: [
			  aMethod methodClass == anotherMethod methodClass and: [
				  aMethod selector == anotherMethod selector and: [ self lookupCode: aMethod sameAs: anotherMethod ] ] ] ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupCode: aCode sameAs: anotherCode [
	"Whether aCode and anotherCode, two CompiledMethods or two CompiledBlocks, run the same code: the same class, header, bytecodes and literals, compared by literalEqual: (the class binding of a method as CompiledCode>>#sameLiteralsAs: compares it), except that blocks among the literals are compared by lookupLiteral:sameAs: (CompiledBlock>>#literalEqual: is identity, and a recompile of the same source makes new blocks), and that a block's last literal (the code it is in) and a method's selector or properties (its pragmas, and caches that tools add) are left out: lookupMethod:sameAs: compares the selectors"

	| count |
	aCode == anotherCode ifTrue: [ ^ true ].
	(aCode class == anotherCode class and: [ aCode header = anotherCode header ]) ifFalse: [ ^ false ].
	aCode endPC = anotherCode endPC ifFalse: [ ^ false ].
	aCode initialPC to: aCode endPC do: [ :index | (aCode at: index) = (anotherCode at: index) ifFalse: [ ^ false ] ].
	count := aCode numLiterals.
	1 to: (aCode class == CompiledBlock
			 ifTrue: [ count - 1 ]
			 ifFalse: [ count - 2 ]) do: [ :index |
		| literal another |
		literal := aCode literalAt: index.
		another := anotherCode literalAt: index.
		(literal == another or: [ (literal literalEqual: another) or: [ self lookupLiteral: literal sameAs: another ] ]) ifFalse: [ ^ false ] ].
	aCode class == CompiledBlock ifTrue: [ ^ true ].
	"the binding of the class; the literal before it, the selector or the properties (pragmas, and caches that tools add: Pharo 13 adds #bcToASTCache to a method replaced by a compile), runs nothing"
	^ (aCode literalAt: count) == (anotherCode literalAt: count) or: [
		  | literal another |
		  literal := aCode literalAt: count.
		  another := anotherCode literalAt: count.
		  literal class == another class and: [
			  literal isAssociation
				  ifTrue: [ literal key = another key and: [ literal value = another value ] ]
				  ifFalse: [ literal = another ] ] ]
]

{ #category : 'lookup' }
VMPrimitiveOverrides class >> lookupLiteral: aLiteral sameAs: anotherLiteral [
	"Whether two literals of the same index in two methods or blocks, which literalEqual: does not unify, are blocks with the same code: two CompiledBlocks of the same code (lookupCode:sameAs:), or two literal BlockClosures of the same class (the clean blocks of Pharo 14 and later, for blocks that refer to nothing outside them) whose variables are identical, or equal as literals, or such blocks in turn (their compiledBlock)"

	aLiteral class == anotherLiteral class ifFalse: [ ^ false ].
	aLiteral class == CompiledBlock ifTrue: [ ^ self lookupCode: aLiteral sameAs: anotherLiteral ].
	(aLiteral isKindOf: BlockClosure) ifFalse: [ ^ false ].
	1 to: aLiteral class instSize do: [ :index |
		| variable another |
		variable := aLiteral instVarAt: index.
		another := anotherLiteral instVarAt: index.
		(variable == another or: [ (variable literalEqual: another) or: [ self lookupLiteral: variable sameAs: another ] ]) ifFalse: [ ^ false ] ].
	^ true
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primCanUnderstand: selector in: aBehavior checks: checks [
	"true or false, as Pharo's Behavior>>#canUnderstand: answers: whether the method dictionary of aBehavior or of one of its superclasses has selector, read as MethodDictionary's code reads it; nil when Pharo's code must answer (the lookup of a message of checks from MethodDictionary or from the class of selector does not reach its method; a dictionary not of the class first in checks, a forwarder on the way, a selector without an identity hash yet, a table that Pharo's code would fail on), or when the primitive failed (checks not of the shape of checksOf:dictionary:, or a VM whose UtilsPlugin is older than 1.4: pharo-vm, docs/UtilsPlugin.md); 0 when the checks hold for no behavior (a lookup from Behavior or from MethodDictionary does not reach its method: lookupFailed:); 1 when Pharo's code must answer for aBehavior whatever the selector (the lookup of a message of checks from the class of aBehavior or of one of its superclasses does not reach its method, or goes through more than 64 classes: lookupAnswer:for:checks:)"

	<primitive: 'primitive_canunderstand' module: 'UtilsPlugin'>
	^ nil
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primImplementorsOf: selector in: behaviors from: start to: stop checks: checks [
	"A new Array, in the order of the elements start to stop of the Array behaviors, of those whose method dictionary has selector, as Behavior>>#includesSelector: selects them, up to the first element that the primitive does not read (not a behavior; the lookup of a message of checks from its class does not reach its method; a dictionary that the probe of primCanUnderstand:in:checks: cannot read), whose index is then the last element; or nil when Pharo's code must answer (a selector without an identity hash, the lookup of basicIdentityHash from its class) or when the primitive failed (behaviors not an Array, start and stop not indexes of it, checks not of the shape of checksOf:dictionary:, or a VM whose UtilsPlugin is older than 1.4: pharo-vm, docs/UtilsPlugin.md); 0 when the checks hold for no behavior (lookupFailed:)"

	<primitive: 'primitive_implementors' module: 'UtilsPlugin'>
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
VMPrimitiveOverrides class >> hasLookup [
	"Whether the VM has a UtilsPlugin with primitive_canunderstand and primitive_implementors (version 1.4 or later)"

	^ self plugin: #lookup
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
	self updateGcd.
	self updateLookup
]

{ #category : 'class initialization' }
VMPrimitiveOverrides class >> initialize [

	Hidden := false.
	Base64Maps := nil.
	self flushPackageIndex.
	PluginsSession := nil.
	self updateGcd.
	SessionManager default registerUserClassNamed: self name.
	SystemAnnouncer uniqueInstance unsubscribe: self.
	SystemAnnouncer uniqueInstance when: MethodAdded , MethodModified , MethodRemoved send: #methodChanged: to: self.
	SystemAnnouncer uniqueInstance when: ClassRemoved send: #classRemoved: to: self.
	self resetLookup
]

{ #category : 'plugins' }
VMPrimitiveOverrides class >> plugin: aSymbol [
	"The answer of plugins at aSymbol; when the cache of this session lacks aSymbol (an older version of this package filled it, and a newer one was loaded in the same session), the VM is asked again"

	^ self plugins at: aSymbol ifAbsent: [
		  PluginsSession := nil.
		  self plugins at: aSymbol ifAbsent: [ false ] ]
]

{ #category : 'system startup' }
VMPrimitiveOverrides class >> startUp: resuming [
	"The image may start on another VM: #gcdSmallBytes again; lookupChecks and implementorsChecks follow its UtilsPlugin, and the methods they name are verified again"

	self updateGcd.
	self verifyLookup
]

{ #category : 'class initialization' }
VMPrimitiveOverrides class >> unload [

	SessionManager default unregisterClassNamed: self name.
	SystemAnnouncer uniqueInstance unsubscribe: self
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
			           at: #lookup put: (self primCanUnderstand: #yourself in: Object checks: self currentLookupMethods first) == true;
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

{ #category : 'packages' }
VMPrimitiveOverrides class >> flushPackageIndex [
	"Forget the index of the names of packages (packageIndexFor:)"

	PackageIndexPackages := nil.
	PackageIndex := nil
]

{ #category : 'packages' }
VMPrimitiveOverrides class >> foldCase: aString table: table [
	"A new ByteString of the characters of aString (a ByteString or a ByteSymbol), each mapped through table as the comparisons of Pharo map it when they ignore the case (String>>#sameAs:, #beginsWith:caseSensitive:, with CaseInsensitiveOrder), or nil when the primitive of MiscPrimitivePlugin failed"

	| size folded |
	size := aString size.
	folded := ByteString new: size.
	folded replaceFrom: 1 to: size with: aString startingAt: 1.
	^ (self primTranslate: folded from: 1 to: size table: table) ifNotNil: [ folded ]
]

{ #category : 'packages' }
VMPrimitiveOverrides class >> packageIndexFor: packages [
	"The index of the names of packages (the dictionary of a PackageOrganizer, from the names of its packages to them), or nil when there is none: at the first lookup after packages changed (or after another dictionary was looked up), which Pharo's code answers, and when the index cannot answer as Pharo's code does (packageIndexOf:table:). The index is built at the second lookup and kept while the dictionary, its size and CaseInsensitiveOrder are the same objects, until PackageOrganizer>>#basicRegisterPackage:, #basicUnregisterPackage: or Package>>#name: drops it (packagesChanged:, packageRenamed:)"

	| table |
	table := String caseInsensitiveOrderForOverrides.
	(PackageIndexPackages == packages and: [ PackageIndexTally = packages size and: [ PackageIndexTable == table ] ]) ifFalse: [
		PackageIndex := nil.
		PackageIndexPackages := packages.
		PackageIndexTally := packages size.
		PackageIndexTable := table.
		^ nil ].
	PackageIndex ifNil: [ PackageIndex := (self packageIndexOf: packages table: table) ifNil: [ false ] ].
	^ PackageIndex == false ifFalse: [ PackageIndex ]
]

{ #category : 'packages' }
VMPrimitiveOverrides class >> packageIndexHookSelectors [
	"The selectors of the methods that drop the index of the names of packages: PackageOrganizer>>#basicRegisterPackage: and #basicUnregisterPackage:, the only ones that change the dictionary of the packages after PackageOrganizer>>#initialize, and Package>>#name:, the only one that changes the name of a Package"

	^ #( #basicRegisterPackage: #basicUnregisterPackage: #name: )
]

{ #category : 'packages' }
VMPrimitiveOverrides class >> packageIndexHooksArePresent [
	"Whether PackageOrganizer>>#basicRegisterPackage:, #basicUnregisterPackage: and Package>>#name: are the overrides that drop the index of the names of packages (they send packagesChanged: or packageRenamed:): Package>>#name: comes with the packages of the versions of Pharo, loaded after VM-Plugins-Primitives-Overrides"

	^ ((PackageOrganizer compiledMethodAt: #basicRegisterPackage: ifAbsent: [ nil ]) ifNil: [ false ] ifNotNil: [ :method | method hasLiteral: #packagesChanged: ])
		  and: [
			  ((PackageOrganizer compiledMethodAt: #basicUnregisterPackage: ifAbsent: [ nil ]) ifNil: [ false ] ifNotNil: [ :method | method hasLiteral: #packagesChanged: ])
				  and: [ (Package compiledMethodAt: #name: ifAbsent: [ nil ]) ifNil: [ false ] ifNotNil: [ :method | method hasLiteral: #packageRenamed: ] ] ]
]

{ #category : 'packages' }
VMPrimitiveOverrides class >> packageIndexOf: packages table: table [
	"A Dictionary from the name of each package of packages, its characters mapped through table (foldCase:table:), to the package, or to the Dictionary itself for the names that two packages map to; or nil when a key of packages is not a ByteSymbol, or not the name of its package, or the package is not a Package or an UndefinedPackage (whose names are their slot, or a constant); also nil when the methods that drop the index are not those of this package (packageIndexHooksArePresent)"

	| index |
	self packageIndexHooksArePresent ifFalse: [ ^ nil ].
	index := Dictionary new: packages size * 2.
	packages keysAndValuesDo: [ :key :package |
		| folded |
		(key class == ByteSymbol and: [ (package class == Package or: [ package class == UndefinedPackage ]) and: [ package name == key ] ]) ifFalse: [ ^ nil ].
		folded := (self foldCase: key table: table) ifNil: [ ^ nil ].
		index at: folded put: ((index includesKey: folded)
				 ifTrue: [ index ]
				 ifFalse: [ package ]) ].
	^ index
]

{ #category : 'packages' }
VMPrimitiveOverrides class >> packageMatchingExtensionName: aString in: packages [
	"What PackageOrganizer>>#packageMatchingExtensionName: answers for aString when packages is its dictionary of packages: the package named aString; else the package whose name is aString ignoring the case; else the package whose name followed by a $- begins aString ignoring the case, the longest; else nil. Or myself when Pharo's code must answer: when hidden, when aString is not a ByteString or a ByteSymbol, when there is no index (packageIndexFor:), and when two packages have the name of the answer ignoring the case (Pharo's code answers the first one it meets)"

	| index table folded found dash position |
	self hidden ifTrue: [ ^ self ].
	(aString class == ByteString or: [ aString class == ByteSymbol ]) ifFalse: [ ^ self ].
	packages at: aString asSymbol ifPresent: [ :package | ^ package ].
	index := (self packageIndexFor: packages) ifNil: [ ^ self ].
	table := PackageIndexTable.
	folded := (self foldCase: aString table: table) ifNil: [ ^ self ].
	found := index at: folded ifAbsent: [ nil ].
	found ifNotNil: [
		^ found == index
			  ifTrue: [ self ]
			  ifFalse: [ found ] ].
	"a name followed by a $- that begins aString: the longest first; an empty name is never chosen"
	dash := Character value: (table at: $- asInteger + 1).
	position := folded size.
	[ position > 1 ] whileTrue: [
		(folded at: position) == dash ifTrue: [
			found := index at: (folded copyFrom: 1 to: position - 1) ifAbsent: [ nil ].
			found ifNotNil: [
				^ found == index
					  ifTrue: [ self ]
					  ifFalse: [ found ] ] ].
		position := position - 1 ].
	^ nil
]

{ #category : 'packages' }
VMPrimitiveOverrides class >> packageRenamed: aPackage [
	"Sent by Package>>#name: before it changes the name of aPackage: the index of the names is dropped when aPackage is in the dictionary it was built from, under its name, and when the index could not be built (the new name may make the keys the names of their packages again)"

	PackageIndex == false ifTrue: [ ^ self flushPackageIndex ].
	PackageIndexPackages ifNotNil: [ :packages | (packages at: aPackage name ifAbsent: [ nil ]) == aPackage ifTrue: [ self flushPackageIndex ] ]
]

{ #category : 'packages' }
VMPrimitiveOverrides class >> packagesChanged: packages [
	"Sent by PackageOrganizer>>#basicRegisterPackage: and #basicUnregisterPackage: before they change packages, their dictionary of packages: the index of the names is dropped when it is about packages"

	packages == PackageIndexPackages ifTrue: [ self flushPackageIndex ]
]

{ #category : 'primitives' }
VMPrimitiveOverrides class >> primTranslate: aByteString from: start to: stop table: table [
	"Not nil (myself) when the bytes start to stop of aByteString have been replaced by the bytes of table (a ByteArray of 256) at their value plus one; nil, aByteString unchanged, when the primitive failed (MiscPrimitivePlugin, the primitive of ByteString class>>#translate:from:to:table:)"

	<primitive: 'primitiveTranslateStringWithTable' module: 'MiscPrimitivePlugin'>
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
