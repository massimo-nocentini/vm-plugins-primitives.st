"
I hold what the overrides of the lookup of packages share: their switch and the index of the names of the packages. The overrides themselves are in the packages `VM-Plugins-Primitives-Overrides-Packages` (`PackageOrganizer>>#packageMatchingExtensionName:`, `#basicRegisterPackage:`, `#basicUnregisterPackage:`), `-Packages-Pharo12` (Pharo 12 and 13) and `-Packages-Pharo14` (Pharo 14 and later) (`Package>>#name:`, whose source differs); the methods they send are in my package, `VM-Plugins-Primitives-Overrides-Packages-Support`, loaded before them.

None of these packages is in an older version of `BaselineOfVMPluginsPrimitives`, and none of their methods is in an older package: loading an older version over this one leaves them as they are, and packages keep being created, registered and found.

- The switch is the value of the global variable `VMPrimitivePackageOverridesActive`, which the overrides read without a message: true when `VMPrimitiveOverrides` is not hidden, false while `VMPrimitiveOverrides hidden: true` (which sets it through my `hidden:`), nil after I am removed from the system (my `unload`). `packageMatchingExtensionName:` runs Pharo's code unless it is true; the three other overrides keep the index up to date unless it is nil, so that the index is right when the switch becomes true again; while it is nil they send nothing to me, and my `initialize` drops the index.
- The index (`indexFor:`) is a Dictionary from the name of each package of the dictionary of a PackageOrganizer, its characters mapped through `CaseInsensitiveOrder` as `String>>#sameAs:` and `#beginsWith:caseSensitive:` map them, to that name (the key of the package), or to an Array of the names when several map to the same characters (Pharo's code then answers: it answers the first one it meets). It holds names only, and the dictionary in a WeakArray, so that it keeps no organizer and no package alive. It is built at the second lookup in the same dictionary that is not a name of a package, and kept up to date by `PackageOrganizer>>#basicRegisterPackage:` and `#basicUnregisterPackage:` (`package:registeredIn:`, `package:unregisteredFrom:`), the only methods that change the dictionary after `PackageOrganizer>>#initialize`. It is dropped when `Package>>#name:` changes the name of a package registered under that name (`packageRenamed:`), and not used while the dictionary object, its size, the table `CaseInsensitiveOrder` or one of these three methods (compared by identity at each use with those it was built with, `hooksAreUnchanged`) is not the one it was built or last updated with.

Unloading these packages removes the methods of Pharo they replaced (Monticello does not put back the method an extension replaced), which Pharo needs: see the README.
"
Class {
	#name : 'VMPrimitivePackageOverrides',
	#superclass : 'Object',
	#classVars : [
		'Hooks',
		'Index',
		'Packages',
		'Table',
		'Tally'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Packages-Support',
	#package : 'VM-Plugins-Primitives-Overrides-Packages-Support'
}

{ #category : 'switch' }
VMPrimitivePackageOverrides class >> active [
	"The switch of the overrides of the lookup of packages, the value of the global variable VMPrimitivePackageOverridesActive, which they read: true when packageMatchingExtensionName: uses the index, that is when VMPrimitiveOverrides is not hidden; false when hidden; nil before I am initialized and after I am removed"

	^ Smalltalk globals at: #VMPrimitivePackageOverridesActive ifAbsent: [ nil ]
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> add: aSymbol to: index [
	"aSymbol, the name of a package about to be registered under it, is added to the index: alone under its characters mapped through Table, or to the Array of the names that map to them"

	| folded entry |
	folded := (self foldCase: aSymbol table: Table) ifNil: [ ^ self flush ].
	entry := index at: folded ifAbsent: [ nil ].
	index at: folded put: (entry
			 ifNil: [ aSymbol ]
			 ifNotNil: [
				 entry isSymbol
					 ifTrue: [ { entry. aSymbol } ]
					 ifFalse: [ entry copyWith: aSymbol ] ])
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> flush [
	"Forget the index and the dictionary it was about: the next lookup is the first one"

	Index := nil.
	Packages := nil.
	Tally := nil.
	Table := nil.
	Hooks := nil
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> foldCase: aString table: table [
	"A new ByteString of the characters of aString (a ByteString or a ByteSymbol), each mapped through table as the comparisons of Pharo map it when they ignore the case (String>>#sameAs:, #beginsWith:caseSensitive:, with CaseInsensitiveOrder), or nil when the primitive of MiscPrimitivePlugin failed"

	| size folded |
	size := aString size.
	folded := ByteString new: size.
	folded replaceFrom: 1 to: size with: aString startingAt: 1.
	^ (self primTranslate: folded from: 1 to: size table: table) ifNotNil: [ folded ]
]

{ #category : 'switch' }
VMPrimitivePackageOverrides class >> hidden: aBoolean [
	"true: PackageOrganizer>>#packageMatchingExtensionName: runs Pharo's code. Sent by VMPrimitiveOverrides class>>#hidden:"

	Smalltalk globals at: #VMPrimitivePackageOverridesActive put: aBoolean ~~ true
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> hookSelectors [
	"The selectors of the overrides that keep the index up to date or drop it: PackageOrganizer>>#basicRegisterPackage: and #basicUnregisterPackage:, the only methods that change the dictionary of the packages after PackageOrganizer>>#initialize, and Package>>#name:, the only one that changes the name of a Package"

	^ #( #basicRegisterPackage: #basicUnregisterPackage: #name: )
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> hooks [
	"The methods of PackageOrganizer>>#basicRegisterPackage:, #basicUnregisterPackage: and Package>>#name: now in their classes, or nil for those that are absent"

	^ {
		  (PackageOrganizer compiledMethodAt: #basicRegisterPackage: ifAbsent: [ nil ]).
		  (PackageOrganizer compiledMethodAt: #basicUnregisterPackage: ifAbsent: [ nil ]).
		  (Package compiledMethodAt: #name: ifAbsent: [ nil ]) }
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> hooksAreOverrides: methods [
	"Whether methods (as hooks answers them) are the overrides that keep the index up to date (they send package:registeredIn:, package:unregisteredFrom: and packageRenamed:): Package>>#name: comes with the packages of the versions of Pharo, loaded after VM-Plugins-Primitives-Overrides-Packages"

	^ ((methods at: 1) ifNil: [ false ] ifNotNil: [ :method | method hasLiteral: #package:registeredIn: ]) and: [
		  ((methods at: 2) ifNil: [ false ] ifNotNil: [ :method | method hasLiteral: #package:unregisteredFrom: ]) and: [
			  (methods at: 3) ifNil: [ false ] ifNotNil: [ :method | method hasLiteral: #packageRenamed: ] ] ]
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> hooksAreUnchanged [
	"Whether PackageOrganizer>>#basicRegisterPackage:, #basicUnregisterPackage: and Package>>#name: are the very methods that were there when the index was built (Hooks): a method compiled without announcements (compileSilently:, SystemAnnouncer suspendAllWhile:) or put in a method dictionary is seen here"

	^ (PackageOrganizer compiledMethodAt: #basicRegisterPackage: ifAbsent: [ nil ]) == (Hooks at: 1) and: [
		  (PackageOrganizer compiledMethodAt: #basicUnregisterPackage: ifAbsent: [ nil ]) == (Hooks at: 2) and: [
			  (Package compiledMethodAt: #name: ifAbsent: [ nil ]) == (Hooks at: 3) ] ]
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> indexFor: packages [
	"The index of the names of packages (the dictionary of a PackageOrganizer, from the names of its packages to them), or nil when there is none: at the first lookup in packages after another dictionary was looked up or after the index was dropped, which Pharo's code answers, and when the index cannot answer as Pharo's code does (indexOf:table:). The index is built at the second lookup, and used while packages, its size, CaseInsensitiveOrder and the methods that keep it up to date are the objects it was built or updated with"

	| table |
	table := String caseInsensitiveOrderForPackageOverrides.
	(Packages notNil and: [ (Packages at: 1) == packages and: [ Tally = packages size and: [ Table == table ] ] ]) ifFalse: [
		Index := nil.
		Hooks := nil.
		Packages := WeakArray with: packages.
		Tally := packages size.
		Table := table.
		^ nil ].
	(Hooks notNil and: [ self hooksAreUnchanged ]) ifFalse: [
		Hooks := self hooks.
		Index := ((self hooksAreOverrides: Hooks) ifTrue: [ self indexOf: packages table: table ]) ifNil: [ false ] ].
	^ Index == false ifFalse: [ Index ]
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> indexOf: packages table: table [
	"A Dictionary from the name of each package of packages, its characters mapped through table (foldCase:table:), to the name, or to an Array of the names that map to the same characters; or nil when a key of packages is not a ByteSymbol, or not the name of its package, or the package is not a Package or an UndefinedPackage (whose names are their slot, or a constant)"

	| index |
	index := Dictionary new: packages size * 2.
	packages keysAndValuesDo: [ :key :package |
		| folded entry |
		(key class == ByteSymbol and: [ (package class == Package or: [ package class == UndefinedPackage ]) and: [ package name == key ] ]) ifFalse: [ ^ nil ].
		folded := (self foldCase: key table: table) ifNil: [ ^ nil ].
		entry := index at: folded ifAbsent: [ nil ].
		index at: folded put: (entry
				 ifNil: [ key ]
				 ifNotNil: [
					 entry isSymbol
						 ifTrue: [ { entry. key } ]
						 ifFalse: [ entry copyWith: key ] ]) ].
	^ index
]

{ #category : 'class initialization' }
VMPrimitivePackageOverrides class >> initialize [
	"The index is dropped: while the switch was nil (before my package was loaded again), the overrides did not keep it up to date"

	self flush.
	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'hooks' }
VMPrimitivePackageOverrides class >> package: aPackage registeredIn: packages [
	"Sent by PackageOrganizer>>#basicRegisterPackage: before it puts aPackage in packages, its dictionary of packages, under the name of aPackage: when the index is about packages, the name is added to it, unless a package is already registered under that name; the index is dropped when the name is not a ByteSymbol, or aPackage not a Package or an UndefinedPackage, or packages was changed by another method, or the index could not be built (the new package may let it be built)"

	| name |
	(Packages notNil and: [ (Packages at: 1) == packages ]) ifFalse: [ ^ self ].
	(Tally = packages size and: [ Index ~~ false and: [ aPackage class == Package or: [ aPackage class == UndefinedPackage ] ] ]) ifFalse: [ ^ self flush ].
	name := aPackage name.
	name class == ByteSymbol ifFalse: [ ^ self flush ].
	(packages includesKey: name) ifTrue: [ ^ self ].
	Tally := Tally + 1.
	Index ifNotNil: [ :index | self add: name to: index ]
]

{ #category : 'hooks' }
VMPrimitivePackageOverrides class >> package: aPackage unregisteredFrom: packages [
	"Sent by PackageOrganizer>>#basicUnregisterPackage: before it removes the name of aPackage from packages, its dictionary of packages: when the index is about packages and the name is there, the name is removed from the index; the index is dropped when aPackage is not a Package or an UndefinedPackage, or packages was changed by another method, or the index could not be built"

	| name |
	(Packages notNil and: [ (Packages at: 1) == packages ]) ifFalse: [ ^ self ].
	(Tally = packages size and: [ Index ~~ false and: [ aPackage class == Package or: [ aPackage class == UndefinedPackage ] ] ]) ifFalse: [ ^ self flush ].
	name := aPackage name.
	(packages includesKey: name) ifFalse: [ ^ self ].
	Tally := Tally - 1.
	Index ifNotNil: [ :index | self remove: name from: index ]
]

{ #category : 'lookup' }
VMPrimitivePackageOverrides class >> packageAt: entry in: packages [
	"The package of packages named entry (a name of the index), or myself when Pharo's code must answer: when entry is the Array of the names that map to the same characters"

	entry isSymbol ifFalse: [ ^ self ].
	^ (packages at: entry ifAbsent: [ nil ]) ifNil: [ self ]
]

{ #category : 'lookup' }
VMPrimitivePackageOverrides class >> packageMatchingExtensionName: aString in: packages [
	"What PackageOrganizer>>#packageMatchingExtensionName: answers for aString when packages is its dictionary of packages: the package named aString; else the package whose name is aString ignoring the case; else the package whose name followed by a $- begins aString ignoring the case, the longest; else nil. Or myself when Pharo's code must answer: when aString is not a ByteString or a ByteSymbol, when there is no index (indexFor:), and when two packages have the name of the answer ignoring the case (Pharo's code answers the first one it meets). No block of mine returns from this method, so that the lookup of the name of a package costs no more than in Pharo's code"

	| index folded entry dash position |
	(aString class == ByteString or: [ aString class == ByteSymbol ]) ifFalse: [ ^ self ].
	(packages at: aString asSymbol ifAbsent: [ nil ]) ifNotNil: [ :package | ^ package ].
	index := self indexFor: packages.
	index ifNil: [ ^ self ].
	folded := self foldCase: aString table: Table.
	folded ifNil: [ ^ self ].
	entry := index at: folded ifAbsent: [ nil ].
	entry ifNotNil: [ ^ self packageAt: entry in: packages ].
	"a name followed by a $- that begins aString: the longest first; an empty name is never chosen"
	dash := Character value: (Table at: $- asInteger + 1).
	position := folded size.
	[ position > 1 ] whileTrue: [
		(folded at: position) == dash ifTrue: [
			entry := index at: (folded copyFrom: 1 to: position - 1) ifAbsent: [ nil ].
			entry ifNotNil: [ ^ self packageAt: entry in: packages ] ].
		position := position - 1 ].
	^ nil
]

{ #category : 'hooks' }
VMPrimitivePackageOverrides class >> packageRenamed: aPackage [
	"Sent by Package>>#name: before it changes the name of aPackage, when aPackage has one (a new package is in no dictionary under its name): the index is dropped when aPackage is registered under its name in the dictionary the index is about (Package>>#renameTo: unregisters it first, and registers it again after), and when the index could not be built (the new name may make the keys the names of their packages again)"

	Index == false ifTrue: [ ^ self flush ].
	Packages ifNotNil: [ :weak |
		(weak at: 1) ifNotNil: [ :packages | (packages at: aPackage name ifAbsent: [ nil ]) == aPackage ifTrue: [ self flush ] ] ]
]

{ #category : 'primitives' }
VMPrimitivePackageOverrides class >> primTranslate: aByteString from: start to: stop table: table [
	"Not nil (myself) when the bytes start to stop of aByteString have been replaced by the bytes of table (a ByteArray of 256) at their value plus one; nil, aByteString unchanged, when the primitive failed (MiscPrimitivePlugin, the primitive of ByteString class>>#translate:from:to:table:)"

	<primitive: 'primitiveTranslateStringWithTable' module: 'MiscPrimitivePlugin'>
	^ nil
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> remove: aSymbol from: index [
	"aSymbol, the name of a package about to be unregistered, is removed from the index; the index is dropped when it does not hold aSymbol"

	| folded entry |
	aSymbol class == ByteSymbol ifFalse: [ ^ self flush ].
	folded := (self foldCase: aSymbol table: Table) ifNil: [ ^ self flush ].
	entry := index at: folded ifAbsent: [ ^ self flush ].
	entry == aSymbol ifTrue: [ ^ index removeKey: folded ].
	(entry isArray and: [ entry identityIncludes: aSymbol ]) ifFalse: [ ^ self flush ].
	entry := entry reject: [ :each | each == aSymbol ].
	index at: folded put: (entry size = 1
			 ifTrue: [ entry first ]
			 ifFalse: [ entry ])
]

{ #category : 'class initialization' }
VMPrimitivePackageOverrides class >> unload [
	"Sent when I am removed from the system (Class>>#removeFromSystem:, before the extension methods of my package are removed): the switch becomes nil, so that the overrides run Pharo's code and send none of the methods of my package, which are removed, then loaded again with me, before my initialize drops the index and sets the switch"

	(Smalltalk globals includesKey: #VMPrimitivePackageOverridesActive) ifTrue: [
		Smalltalk globals at: #VMPrimitivePackageOverridesActive put: nil ]
]
