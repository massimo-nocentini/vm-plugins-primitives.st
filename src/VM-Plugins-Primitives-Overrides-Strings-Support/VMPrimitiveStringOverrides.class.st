"
I hold what the override of `String>>#substrings:` (package `VM-Plugins-Primitives-Overrides-Strings`, also behind `substrings`) sends: it lets `primitive_strtok_r` of the `UtilsPlugin` (every version) copy the pieces of a ByteString or a ByteSymbol between separators that are exactly a ByteString or a ByteSymbol, a CharacterSet or an Array of Characters below 256; it splits the other ByteStrings and ByteSymbols by a CharacterSet by reading its map in Smalltalk (`String>>#substringsReadingMap:`, 0.55 to 0.87 times Pharo's time on both VMs), and the rest by `String>>#substringsByIncludes:`, which sends the messages of Pharo's code in its order without its WriteStream (0.6 to 1.0 times its time).

- The switch is the value of the global variable `VMPrimitiveStringOverridesMinimum`, which the override reads first, without a message: nil when `VMPrimitiveOverrides` is hidden, on a VM without the UtilsPlugin, before my `initialize` and after I am removed (my `unload`), and Pharo's code then runs; else the smallest size of a receiver that the plugin splits by `CSSeparators`, the set of `substrings` (8 on Cog, 4 on the interpreter). The global variable `VMPrimitiveStringOverridesSetMinimum` holds the smallest size for the other CharacterSets (nil on Cog: none; 8 on the interpreter), and my class variable `MapMinimum` the smallest size for which a set without kept bytes is split by `String>>#substringsByMap:` (nil on Cog: none; 12 on the interpreter). `minimumsOfThisVM` says why. ByteString separators take the primitive from 1 character on, Arrays from 2. `minimums` answers the three, for the tests; `minimums:` sets them. Shorter receivers, and sets without kept bytes, are split by `substringsReadingMap:` (`substringsOf:byCharacterSet:from:`); everything else of an exact ByteString, ByteSymbol, WideString or WideSymbol by `substringsByIncludes:`; an empty ByteString or ByteSymbol answers a new empty Array at once.
- A CharacterSet is read from a copy of its map, kept with its bytes in one of 16 slots (`bytesOf:map:`), chosen by the identity hash of the set: the first or the second of two slots. A set seen for the first time is put in a slot alone, without a copy; at its second call its map is copied, and the bytes are read from the copy (`bytesOfMap:`) and kept beside it; then each call compares the set's map with the copy (`ByteArray>>#=`, a primitive), and a map that differs puts the set back alone. Another process changing a set cannot make the bytes differ from the copy beside them: the copy is made by one primitive and the bytes are read from it.
- An Array is read at each call: a ByteString of its elements when each is a Character below 256 (`bytesOfCharacters:`, which looks at the last element first), else `substringsByIncludes:`. The last Array found with another element (`FailedArray`) goes to `substringsByIncludes:` at once when sent again.
- The slots and `FailedArray` are emptied at each start of the image, before each save (`startUp:`, `shutDown:`) and by `hidden:`: no set or Array is saved with the image, and none is kept across sessions.
- A receiver of more than 65,536 characters is split in parts of at least 65,536 characters that end at a separator (`chunksOf:byBytes:size:`): the primitive allocates all the pieces at once and grows no space, so on texts whose pieces needed more than the free space (16 to 50 MB in node) it failed, after a whole attempt. The separators are copied once for all the parts, and a part whose last character, as copied, is no longer a separator (another process changed the receiver) makes the whole split go to `substringsByIncludes:`.

None of these packages is in an older version of `BaselineOfVMPluginsPrimitives`, and none of my methods is in an older package: loading an older version over this one leaves them as they are, and `substrings:` keeps working (its `VMPrimitiveOverrides hidden:` then no longer switches them). Unloading the package of the override removes Pharo's `String>>#substrings:` (Monticello does not put back the method an extension replaced), which Pharo needs: see the README.
"
Class {
	#name : 'VMPrimitiveStringOverrides',
	#superclass : 'Object',
	#classVars : [
		'AllBytes',
		'FailedArray',
		'MapMinimum',
		'SeparatorMaps'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Strings-Support',
	#package : 'VM-Plugins-Primitives-Overrides-Strings-Support'
}

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> bytesOf: aCharacterSet map: map [
	"The bytes kept for aCharacterSet (exactly a CharacterSet) whose map is map, a ByteArray of 256: a ByteArray of the values below 256 of its characters. Nil when aCharacterSet has no kept bytes: at its first call, when its map differs from the copy kept with them (it is then put back alone in its slot), or when another set took its slot.
	SeparatorMaps has 16 slots; those of a set are the first and the second one of its identity hash (basicIdentityHash, a primitive: CharacterSet does not change identityHash). A slot is nil, a set seen once, or an entry { a set. a copy of its map. the bytes of that copy }. A set seen for the first time goes into its first slot, or into its second one when only the first holds kept bytes; its second call copies its map and reads the bytes from the copy (bytesOf:map:in:at:)"

	| maps hash slot entry other |
	maps := SeparatorMaps.
	hash := aCharacterSet basicIdentityHash.
	slot := (hash bitAnd: 15) + 1.
	entry := maps at: slot.
	entry == aCharacterSet ifTrue: [ ^ self bytesOf: aCharacterSet map: map in: maps at: slot ].
	(entry class == Array and: [ (entry at: 1) == aCharacterSet ]) ifTrue: [
		(entry at: 2) = map ifTrue: [ ^ entry at: 3 ].
		maps at: slot put: aCharacterSet.
		^ nil ].
	other := ((hash bitShift: -4) bitAnd: 15) + 1.
	other = slot ifFalse: [
		| second |
		second := maps at: other.
		second == aCharacterSet ifTrue: [ ^ self bytesOf: aCharacterSet map: map in: maps at: other ].
		(second class == Array and: [ (second at: 1) == aCharacterSet ]) ifTrue: [
			(second at: 2) = map ifTrue: [ ^ second at: 3 ].
			maps at: other put: aCharacterSet.
			^ nil ].
		(entry class == Array and: [ second class ~~ Array ]) ifTrue: [ slot := other ] ].
	maps at: slot put: aCharacterSet.
	^ nil
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> bytesOf: aCharacterSet map: map in: maps at: slot [
	"The second call for aCharacterSet, alone in the slot of maps: a copy of map, made at once by a primitive, and its bytes, kept in a new entry of that slot"

	| copy bytes |
	copy := map copy.
	bytes := self bytesOfMap: copy.
	maps at: slot put: {
			aCharacterSet.
			copy.
			bytes }.
	^ bytes
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> bytesOfCharacters: anArray [
	"A ByteString of the elements of anArray when each is a Character below 256, in their order; else nil (Pharo's code compares the other elements with =). For a ByteString or a ByteSymbol, includes: of such an Array answers true exactly for those characters. The last element is looked at first, before the ByteString is made: an Array of other elements that ends with one (as { $  . Character value: 8364 }) answers nil at once (on Cog 1.08 instead of 1.16 times Pharo's time for 5 characters split by such a new Array each time, the cost of the look; 1.06 instead of 1.14 in node)"

	| size bytes each |
	(size := anArray size) = 0 ifTrue: [ ^ ByteString new ].
	each := anArray at: size.
	(each class == Character and: [ each asInteger < 256 ]) ifFalse: [ ^ nil ].
	bytes := ByteString new: size.
	1 to: size do: [ :index |
		each := anArray at: index.
		(each class == Character and: [ each asInteger < 256 ]) ifFalse: [ ^ nil ].
		bytes at: index put: each ].
	^ bytes
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> bytesOfMap: map [
	"A ByteArray of the values below 256 whose byte in map (a ByteArray of 256) is not 0, in order: the indices less one that primitiveFindFirstInString of the MiscPrimitivePlugin finds in a ByteString of the 256 bytes, one call for each value and one more"

	| all bytes count index |
	all := AllBytes ifNil: [ AllBytes := String withAll: ((0 to: 255) collect: [ :each | Character value: each ]) ].
	bytes := ByteArray new: 256.
	count := 0.
	index := 0.
	[ (index := ByteString findFirstInString: all inSet: map startingAt: index + 1) = 0 ] whileFalse: [
		bytes at: (count := count + 1) put: index - 1 ].
	^ bytes copyFrom: 1 to: count
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> chunkSize [
	"The size of the parts in which the override splits a longer receiver: their pieces need at most 17 times as many bytes, about 1 MB"

	^ 65536
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> chunksOf: aString byBytes: delimiters [

	^ self chunksOf: aString byBytes: delimiters size: self chunkSize
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> chunksOf: aString byBytes: delimiters size: chunkSize [
	"The pieces of aString (exactly a ByteString or a ByteSymbol) between the bytes of delimiters (an object of bytes), as primSplitBytesBy:inclusive: answers them with false, for one part of aString after another: each part has at least chunkSize characters and ends at a delimiter (found by primitiveFindFirstInString) or at the end of aString, so that no piece crosses two parts. Nil when the primitive fails on a part, or when the last character of a copied part is no longer a delimiter: the override then answers for the whole of aString by String>>#substringsByIncludes:.
	Another process may change aString or delimiters meanwhile. delimiters is copied once (one primitive), and that copy gives the map and every call of the primitive; each part is copied by one primitive (copyFrom:to:) and split as copied, so its pieces are those of aString at that moment; a part is kept only when its last character, as copied, is a delimiter, so that no piece of the answer runs from one part into the next. The answer is then the one of Pharo's code reading the characters of each part at the moment of its copy, the parts in order"

	| bytes map size pieces start stop part |
	bytes := delimiters copy.
	map := ByteArray new: 256.
	1 to: bytes size do: [ :index | map at: (bytes basicAt: index) + 1 put: 1 ].
	size := aString size.
	pieces := (Array new: size // 64 + 10) writeStream.
	start := 1.
	[ start <= size ] whileTrue: [
		stop := start + chunkSize - 1.
		stop < size
			ifTrue: [
				stop := ByteString findFirstInString: aString inSet: map startingAt: stop.
				stop = 0 ifTrue: [ stop := size ] ]
			ifFalse: [ stop := size ].
		part := (start = 1 and: [ stop = size ])
			        ifTrue: [ aString ]
			        ifFalse: [ aString copyFrom: start to: stop ].
		(stop < size and: [ (map at: (part basicAt: part size) + 1) = 0 ]) ifTrue: [ ^ nil ].
		pieces nextPutAll: ((part primSplitBytesBy: bytes inclusive: false) ifNil: [ ^ nil ]).
		start := stop + 1 ].
	^ pieces contents
]

{ #category : 'maps' }
VMPrimitiveStringOverrides class >> clearMaps [
	"Empty the slots of the CharacterSets (#bytesOf:map:): at each start of the image, before each save, and when hidden: is sent"

	SeparatorMaps := Array new: 16.
	FailedArray := nil
]

{ #category : 'plugins' }
VMPrimitiveStringOverrides class >> hasStrtok [
	"Whether the VM has a UtilsPlugin, whose primitive_strtok_r every version has (asked by #hidden:, at the load and at each start of the image)"

	^ ('' primSplitBytesBy: '' inclusive: false) notNil
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> hidden: aBoolean [
	"true: String>>#substrings: runs Pharo's code (VMPrimitiveStringOverridesMinimum nil); false: it takes the UtilsPlugin when the VM has one, with the smallest sizes of this VM (minimumsOfThisVM). Sent by VMPrimitiveOverrides class>>#hidden:, by my initialize and at each start of the image. The slots of the CharacterSets are emptied"

	self clearMaps.
	self minimums: ((aBoolean ~~ true and: [ self hasStrtok ])
			 ifTrue: [ self minimumsOfThisVM ]
			 ifFalse: [ #( nil nil nil ) ])
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> minimums: anArray [
	"Set the smallest sizes, in the form that minimums answers: MapMinimum and the global variable VMPrimitiveStringOverridesSetMinimum first, so that the override never reads them unset, VMPrimitiveStringOverridesMinimum (the switch) last"

	MapMinimum := anArray at: 3.
	Smalltalk globals at: #VMPrimitiveStringOverridesSetMinimum put: (anArray at: 2).
	Smalltalk globals at: #VMPrimitiveStringOverridesMinimum put: (anArray at: 1)
]

{ #category : 'class initialization' }
VMPrimitiveStringOverrides class >> initialize [

	AllBytes := nil.
	self hidden: VMPrimitiveOverrides hidden.
	SessionManager default registerUserClassNamed: self name
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> minimums [
	"The switch that String>>#substrings: reads, without a message: nil when the global variable VMPrimitiveStringOverridesMinimum is nil and it runs Pharo's code; else { the smallest size of a receiver that it splits by CSSeparators (the set of #substrings) with the UtilsPlugin, the value of that variable. the smallest size for the other CharacterSets, the value of VMPrimitiveStringOverridesSetMinimum, nil for none. the smallest size for which a set without kept bytes is split by String>>#substringsByMap:, MapMinimum, nil for none }; smaller receivers are split by String>>#substringsByIncludes:"

	^ (Smalltalk globals at: #VMPrimitiveStringOverridesMinimum ifAbsent: [ nil ]) ifNotNil: [ :minimum | {
			  minimum.
			  (Smalltalk globals at: #VMPrimitiveStringOverridesSetMinimum).
			  MapMinimum } ]
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> minimumsOfThisVM [
	"{ the smallest size of a receiver split by the UtilsPlugin for CSSeparators. for the other CharacterSets. the smallest size for substringsByMap: of a set without kept bytes }, measured on Pharo 15 against Pharo's code (the fastest of 7 rounds natively, 5 in node, 1,000 calls).
	On Cog: 8 for CSSeparators, whose bytes are kept after its second call: below, substringsReadingMap: is faster than the look at its slot and the call of the primitive (0.79 to 0.86 times Pharo's time on 1 to 7 characters; the plugin 0.86 to 0.89 on 4, about 0.82 on 6), from 8 on the plugin (0.71 on 8, 0.47 on 20, against 0.76 and 0.78); no other CharacterSet (nil): a set without kept bytes would cost the look at its slots, 0.06 to 0.09 us, 1.1 to 1.6 times Pharo's time with Pharo's code after it, while substringsReadingMap: takes 0.7 to 0.86 times on 1 to 80 characters, kept or not; nil for substringsByMap:, slower than substringsReadingMap: on Cog.
	On the interpreter: 4 for CSSeparators (substringsReadingMap: 0.8 to 0.84 on 1 to 3 characters, the plugin 0.62 on 4, 0.27 on 20); 8 for the other sets: below, the look at the slots of a set not kept took a third of Pharo's time on 4 characters (1.07 to 1.26 times it with what follows), where substringsReadingMap: alone takes 0.75 to 0.86; from 8 on 0.43 with kept bytes, 0.86 to 0.9 without; 12 for substringsByMap:, from where it is faster than substringsReadingMap: (0.48 to 0.68 against 0.63 to 0.69 on 12 to 80 characters)"

	^ Smalltalk vm isRunningCogit
		  ifTrue: [ #( 8 nil nil ) ]
		  ifFalse: [ #( 4 8 12 ) ]
]

{ #category : 'system startup' }
VMPrimitiveStringOverrides class >> shutDown: quitting [
	"No CharacterSet is saved with the image"

	self clearMaps
]


{ #category : 'system startup' }
VMPrimitiveStringOverrides class >> startUp: resuming [
	"The image may start on another VM: the switch again, and the slots emptied"

	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> substringsOf: aString byArray: anArray [
	"What String>>#substrings: answers for aString, exactly a ByteString or a ByteSymbol and not empty, and anArray, exactly an Array, or nil when the override must answer by String>>#substringsByIncludes:: an element that is not a Character below 256, a failed primitive. The last Array that had such an element (FailedArray) answers nil at once, without its elements being read again: substringsByIncludes: answers for any Array, so this choice only saves the walk of bytesOfCharacters: for a literal Array sent again (0.03 to 0.06 us on Cog, 0.1 to 0.3 us on the interpreter)"

	| bytes |
	anArray == FailedArray ifTrue: [ ^ nil ].
	bytes := self bytesOfCharacters: anArray.
	bytes ifNil: [
		FailedArray := anArray.
		^ nil ].
	^ self substringsOf: aString byBytes: bytes
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> substringsOf: aString byCharacterSet: aCharacterSet from: least [
	"What String>>#substrings: answers for aString, exactly a ByteString or a ByteSymbol and not empty, and aCharacterSet, exactly a CharacterSet, or nil when the override must answer by String>>#substringsByIncludes:: a map that is not a ByteArray of 256, a failed primitive. From least characters on (nil: never) the UtilsPlugin splits aString by the kept bytes of the set (bytesOf:map:); a set without kept bytes, and a shorter aString, are split by reading the map: by substringsByMap: from MapMinimum characters on (nil: never), else by substringsReadingMap:"

	| map |
	map := aCharacterSet byteArrayMap.
	(map class == ByteArray and: [ map size = 256 ]) ifFalse: [ ^ nil ].
	least ifNotNil: [
		aString size >= least ifTrue: [
			(self bytesOf: aCharacterSet map: map) ifNotNil: [ :bytes | ^ self substringsOf: aString byBytes: bytes ].
			MapMinimum ifNotNil: [ :size | aString size >= size ifTrue: [ ^ aString substringsByMap: map ] ] ] ].
	^ aString substringsReadingMap: map
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> substringsOf: aString byBytes: delimiters [
	"The pieces of aString between the bytes of delimiters, by one call of the primitive, or by parts of the chunk size for a longer aString; nil when the primitive fails"

	^ aString size <= self chunkSize
		  ifTrue: [ aString primSplitBytesBy: delimiters inclusive: false ]
		  ifFalse: [ self chunksOf: aString byBytes: delimiters ]
]

{ #category : 'class initialization' }
VMPrimitiveStringOverrides class >> unload [
	"Sent when I am removed from the system (Class>>#removeFromSystem:, before the extension methods of my package are removed): the switch becomes nil, so that String>>#substrings: runs Pharo's code and sends none of the methods of my package"

	(Smalltalk globals includesKey: #VMPrimitiveStringOverridesMinimum) ifTrue: [
		Smalltalk globals at: #VMPrimitiveStringOverridesMinimum put: nil ].
	SessionManager default unregisterClassNamed: self name
]
