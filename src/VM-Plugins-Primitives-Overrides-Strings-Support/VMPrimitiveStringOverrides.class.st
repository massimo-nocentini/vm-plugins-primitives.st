"
I hold what the override of `String>>#substrings:` (package `VM-Plugins-Primitives-Overrides-Strings`, also behind `substrings`) sends: it lets `primitive_strtok_r` of the `UtilsPlugin` (every version) copy the pieces of a ByteString or a ByteSymbol between separators that are exactly a ByteString or a ByteSymbol, a CharacterSet or an Array of Characters below 256.

- The switch is the value of the global variable `VMPrimitiveStringOverridesMinimum`, which the override reads without a message: nil when `VMPrimitiveOverrides` is hidden, on a VM without the UtilsPlugin, before my `initialize` and after I am removed (my `unload`), and Pharo's code then runs; else the smallest size of a receiver that it splits by `CSSeparators`, the set of `substrings` (4 on Cog, 2 on the interpreter). The global variable `VMPrimitiveStringOverridesSetMinimum` holds the smallest size for the other CharacterSets: nil on Cog (none: Pharo's code), 4 on the interpreter (`minimumsOfThisVM`, which says why). ByteString separators take the primitive from 1 character on, Arrays from 2. `minimums` answers both, for the tests; `minimums:` sets them.
- A CharacterSet is read from a copy of its map, kept with its bytes in one of 16 slots (`bytesOf:map:`), chosen by the identity hash of the set: the first or the second of two slots. A set seen for the first time is put in a slot alone, without a copy; at its second call its map is copied, and the bytes are read from the copy (`bytesOfMap:`) and kept beside it; then each call compares the set's map with the copy (`ByteArray>>#=`, a primitive), and a map that differs puts the set back alone. A set without kept bytes is split by `String>>#substringsByMap:` on the interpreter, by Pharo's code on Cog (`splitsByMap`). Another process changing a set cannot make the bytes differ from the copy beside them: the copy is made by one primitive and the bytes are read from it.
- The slots are emptied at each start of the image, before each save (`startUp:`, `shutDown:`) and by `hidden:`: no set is saved with the image, and none is kept across sessions.
- An Array is read at each call: a ByteString of its elements when each is a Character below 256 (`bytesOfCharacters:`), else Pharo's code.
- A receiver of more than 65,536 characters is split in parts of at least 65,536 characters that end at a separator (`chunksOf:byBytes:size:`): the primitive allocates all the pieces at once and grows no space, so on texts whose pieces needed more than the free space (16 to 50 MB in node) it failed, after a whole attempt, and Pharo's code ran.

None of these packages is in an older version of `BaselineOfVMPluginsPrimitives`, and none of my methods is in an older package: loading an older version over this one leaves them as they are, and `substrings:` keeps working (its `VMPrimitiveOverrides hidden:` then no longer switches them). Unloading the package of the override removes Pharo's `String>>#substrings:` (Monticello does not put back the method an extension replaced), which Pharo needs: see the README.
"
Class {
	#name : 'VMPrimitiveStringOverrides',
	#superclass : 'Object',
	#classVars : [
		'AllBytes',
		'SeparatorMaps',
		'SplitsByMap'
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
	"A ByteString of the elements of anArray when each is a Character below 256, in their order; else nil (Pharo's code compares the other elements with =). For a ByteString or a ByteSymbol, includes: of such an Array answers true exactly for those characters"

	| bytes |
	bytes := ByteString new: anArray size.
	1 to: anArray size do: [ :index |
		| each |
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
	"The pieces of aString (exactly a ByteString or a ByteSymbol) between the bytes of delimiters (an object of bytes), as primSplitBytesBy:inclusive: answers them with false, for one part of aString after another: each part has at least chunkSize characters and ends at a delimiter (found by primitiveFindFirstInString) or at the end of aString, so that no piece crosses two parts. Nil when the primitive fails on a part: Pharo's code then answers for the whole of aString"

	| map size pieces start stop part |
	map := ByteArray new: 256.
	1 to: delimiters size do: [ :index | map at: (delimiters basicAt: index) + 1 put: 1 ].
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
		pieces nextPutAll: ((part primSplitBytesBy: delimiters inclusive: false) ifNil: [ ^ nil ]).
		start := stop + 1 ].
	^ pieces contents
]

{ #category : 'maps' }
VMPrimitiveStringOverrides class >> clearMaps [
	"Empty the slots of the CharacterSets (#bytesOf:map:): at each start of the image, before each save, and when hidden: is sent"

	SeparatorMaps := Array new: 16
]

{ #category : 'plugins' }
VMPrimitiveStringOverrides class >> hasStrtok [
	"Whether the VM has a UtilsPlugin, whose primitive_strtok_r every version has (asked by #hidden:, at the load and at each start of the image)"

	^ ('' primSplitBytesBy: '' inclusive: false) notNil
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> hidden: aBoolean [
	"true: String>>#substrings: runs Pharo's code (VMPrimitiveStringOverridesMinimum nil); false: it takes the UtilsPlugin when the VM has one, with the smallest sizes of this VM (minimumsOfThisVM). Sent by VMPrimitiveOverrides class>>#hidden:, by my initialize and at each start of the image. The slots of the CharacterSets are emptied"

	| minimums |
	SplitsByMap := Smalltalk vm isRunningCogit not.
	self clearMaps.
	minimums := (aBoolean ~~ true and: [ self hasStrtok ])
		            ifTrue: [ self minimumsOfThisVM ]
		            ifFalse: [ #( nil nil ) ].
	self minimums: minimums
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> minimums: anArray [
	"Set the global variables that String>>#substrings: reads: VMPrimitiveStringOverridesSetMinimum first (nil: no CharacterSet but CSSeparators), so that the override never reads it unset"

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
	"The switch that String>>#substrings: reads, without a message: nil when the global variable VMPrimitiveStringOverridesMinimum is nil and it runs Pharo's code; else { the smallest size of a receiver that it splits by CSSeparators (the set of #substrings), the value of that variable. the smallest size for the other CharacterSets, the value of VMPrimitiveStringOverridesSetMinimum, nil for none }"

	^ (Smalltalk globals at: #VMPrimitiveStringOverridesMinimum ifAbsent: [ nil ]) ifNotNil: [ :minimum | {
			  minimum.
			  (Smalltalk globals at: #VMPrimitiveStringOverridesSetMinimum) } ]
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> minimumsOfThisVM [
	"On Cog: 4 for CSSeparators, whose bytes are kept after its second call: below, the look at its slot (0.05 us) and the call of the primitive (0.13 us) cost more than Pharo's loop (0.18 to 0.23 us for 3 characters, 1.07 to 1.19 times its time; 1.0 to 1.09 times for 4 characters, 0.92 to 1.0 for 5); no other CharacterSet (nil): a set without kept bytes would cost 0.06 to 0.09 us on top of Pharo's code, 1.1 to 1.6 times its time on strings of 1 to 32 characters (substringsByMap: is slower still on Cog: primitiveFindFirstInString costs 0.04 us a call). On the interpreter: 2 for CSSeparators (for 1 character the primitive is as fast as Pharo's loop), 4 for the other sets: below, a set without kept bytes, split by substringsByMap:, takes 1.2 to 1.4 times Pharo's time, more than the comparisons that lead to Pharo's code (1.1 times); from 4 on 0.8 to 1.14 times, from 8 on 0.5 to 0.97 times, and 0.3 to 0.7 times with kept bytes"

	^ Smalltalk vm isRunningCogit
		  ifTrue: [ #( 4 nil ) ]
		  ifFalse: [ #( 2 4 ) ]
]

{ #category : 'system startup' }
VMPrimitiveStringOverrides class >> shutDown: quitting [
	"No CharacterSet is saved with the image"

	self clearMaps
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> splitsByMap [
	"Whether a CharacterSet without kept bytes is split by String>>#substringsByMap: (on the interpreter), or by Pharo's code (on Cog)"

	^ SplitsByMap == true
]

{ #category : 'system startup' }
VMPrimitiveStringOverrides class >> startUp: resuming [
	"The image may start on another VM: the switch again, and the slots emptied"

	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> substringsOf: aString byArray: anArray [
	"What String>>#substrings: answers for aString, exactly a ByteString or a ByteSymbol and not empty, and anArray, exactly an Array, or nil when Pharo's code must answer: an element that is not a Character below 256, a failed primitive"

	^ (self bytesOfCharacters: anArray) ifNotNil: [ :bytes | self substringsOf: aString byBytes: bytes ]
]

{ #category : 'splitting' }
VMPrimitiveStringOverrides class >> substringsOf: aString byCharacterSet: aCharacterSet [
	"What String>>#substrings: answers for aString, exactly a ByteString or a ByteSymbol and not empty, and aCharacterSet, exactly a CharacterSet, or nil when Pharo's code must answer: a map that is not a ByteArray of 256, a set without kept bytes on Cog, a failed primitive. A set without kept bytes is split by substringsByMap: on the interpreter"

	| map |
	map := aCharacterSet byteArrayMap.
	(map class == ByteArray and: [ map size = 256 ]) ifFalse: [ ^ nil ].
	(self bytesOf: aCharacterSet map: map) ifNotNil: [ :bytes | ^ self substringsOf: aString byBytes: bytes ].
	^ SplitsByMap == true
		  ifTrue: [ aString substringsByMap: map ]
		  ifFalse: [ nil ]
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
