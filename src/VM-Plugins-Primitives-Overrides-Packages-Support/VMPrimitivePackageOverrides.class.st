"
I hold what the overrides of the lookup of packages share: their switch and the index of the names of the packages. The overrides themselves are in the packages `VM-Plugins-Primitives-Overrides-Packages` (`PackageOrganizer>>#packageMatchingExtensionName:`, `#basicRegisterPackage:`, `#basicUnregisterPackage:`), `-Packages-Pharo12` (Pharo 12 and 13) and `-Packages-Pharo14` (Pharo 14 and later) (`Package>>#name:`, whose source differs); the methods they send are in my package, `VM-Plugins-Primitives-Overrides-Packages-Support`, loaded before them.

None of these packages is in an older version of `BaselineOfVMPluginsPrimitives`, and none of their methods is in an older package: loading an older version over this one leaves them as they are, and packages keep being created, registered and found.

- The switch is the value of the global variable `VMPrimitivePackageOverridesActive`, which the overrides read without a message: true when `VMPrimitiveOverrides` is not hidden, false while `VMPrimitiveOverrides hidden: true` (which sets it through my `hidden:`), nil after I am removed from the system (my `unload`). `packageMatchingExtensionName:` runs Pharo's code unless it is true; the three other overrides keep the index up to date unless it is nil, so that the index is right when the switch becomes true again; while it is nil they send nothing to me, and my `initialize` drops the index.
- A lookup (`packageMatchingExtensionName:in:of:`, for a PackageOrganizer that is not of a subclass and a ByteString or a ByteSymbol) looks the name up as a key of the dictionary of the organizer first, as Pharo's code does, but without making a ByteString a Symbol (`Symbol class>>#findInterned:`); then in the index, unless the dictionary holds two packages or fewer (in the WebAssembly VM, the index costs more than Pharo's code there); and when the index cannot answer, it runs the rest of Pharo's code (`pharoPackageMatchingExtensionName:in:`), so that the key is not looked up twice.
- The index (`indexFor:`) is a Dictionary from the name of each package of the dictionary of a PackageOrganizer, its characters mapped through `CaseInsensitiveOrder` as `String>>#sameAs:` and `#beginsWith:caseSensitive:` map them, to that name (the key of the package), or to an Array of the names when several map to the same characters (Pharo's code then answers: it answers the first one it meets). It holds names only, and the dictionary in a WeakArray, so that it keeps no organizer and no package alive.
- There is one index, about one dictionary (`Packages`). A lookup in another dictionary is answered without the index, and leaves it, while it is built and its dictionary is alive; that dictionary becomes the one the index is about (`reset:`) when the index could not be built or its dictionary was collected, or when the index is not built yet and that dictionary is looked up for the second time since (`takesIndex:from:`, `Candidate`). The index is built at the second lookup in its dictionary of a name that is not a key there.
- It is kept up to date by `PackageOrganizer>>#basicRegisterPackage:` and `#basicUnregisterPackage:` (`package:registeredIn:`, `package:unregisteredFrom:`), the only methods that change the dictionary after `PackageOrganizer>>#initialize`. It is dropped when `Package>>#name:` changes the name of a package registered under that name (`packageRenamed:`), and not used while the dictionary object, its size, the table `CaseInsensitiveOrder` or one of these three methods (compared by identity at each use with those it was built with, `hooksAreUnchanged:`) is not the one it was built or last updated with.
- Other processes: every change of the index or of the dictionary it is about adds 2 to `Changes`, without a process switch between the checks that allow it and the count; it is odd while a method updates the index. A lookup reads the index only while `Changes` is even and the value it read before; otherwise Pharo's code answers. A method that updates the index drops it when `Changes` moved since it began or while it updated the index. An index whose build saw `Changes` move, or the size of the dictionary change, is dropped instead of used: a package registered or unregistered by another process while the dictionary was being read may be missing from it.

Unloading these packages removes the methods of Pharo they replaced (Monticello does not put back the method an extension replaced), which Pharo needs: see the README.
"
Class {
	#name : 'VMPrimitivePackageOverrides',
	#superclass : 'Object',
	#classVars : [
		'Candidate',
		'Changes',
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
VMPrimitivePackageOverrides class >> changes [
	"The count of the changes of the index and of the dictionary it is about (Changes): 2 more at each change, drop or replacement, and odd while a method updates the index. A lookup, an update or a build of the index during which it moved does not use the index"

	^ Changes
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> flush [
	"Forget the index and the dictionary it was about: the next lookup is the first one. Changes becomes the next even count, also when a method was updating the index (that method then drops it again). Only assignments, so that no other process runs in between"

	Changes := ((Changes ifNil: [ 0 ]) bitOr: 1) + 1.
	Index := nil.
	Packages := nil.
	Tally := nil.
	Table := nil.
	Hooks := nil.
	Candidate := nil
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
	"Whether the index was built (Hooks) and PackageOrganizer>>#basicRegisterPackage:, #basicUnregisterPackage: and Package>>#name: are the very methods that were there then (hooksAreUnchanged:)"

	^ Hooks
		  ifNil: [ false ]
		  ifNotNil: [ :methods | self hooksAreUnchanged: methods ]
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> hooksAreUnchanged: methods [
	"Whether PackageOrganizer>>#basicRegisterPackage:, #basicUnregisterPackage: and Package>>#name: are the very methods of methods (as hooks answers them, when the index was built): a method compiled without announcements (compileSilently:, SystemAnnouncer suspendAllWhile:) or put in a method dictionary is seen here"

	^ (PackageOrganizer compiledMethodAt: #basicRegisterPackage: ifAbsent: [ nil ]) == (methods at: 1) and: [
		  (PackageOrganizer compiledMethodAt: #basicUnregisterPackage: ifAbsent: [ nil ]) == (methods at: 2) and: [
			  (Package compiledMethodAt: #name: ifAbsent: [ nil ]) == (methods at: 3) ] ]
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> indexFor: packages [
	"The index of the names of packages (the dictionary of a PackageOrganizer, from the names of its packages to them), the dictionary the index is about, or nil when there is none: at the first lookup in packages after the index was dropped, which Pharo's code answers, when the index cannot answer as Pharo's code does (indexOf:table:), while a method updates the index (Changes is odd), and when another process changed the packages or the index while this method ran (Changes moved, or the size of packages while the index was built). The index is built at the second lookup, and used while packages, its size, CaseInsensitiveOrder and the methods that keep it up to date are the objects it was built or updated with. Everything is read once, before any message, so that another process that drops the index or builds another one meanwhile is seen"

	| changes weak hooks index table |
	changes := Changes.
	weak := Packages.
	hooks := Hooks.
	index := Index.
	table := String caseInsensitiveOrderForPackageOverrides.
	changes ifNil: [
		self reset: packages.
		^ nil ].
	"a method updates the index"
	(changes bitAnd: 1) = 0 ifFalse: [ ^ nil ].
	(weak notNil and: [ (weak at: 1) == packages and: [ Tally = packages size and: [ Table == table ] ] ]) ifFalse: [
		self reset: packages.
		^ nil ].
	(hooks notNil and: [ self hooksAreUnchanged: hooks ]) ifTrue: [
		"no process switch from this check to the answer"
		Changes == changes ifFalse: [ ^ nil ].
		^ index == false ifFalse: [ index ] ].
	hooks := self hooks.
	index := ((self hooksAreOverrides: hooks) ifTrue: [ self indexOf: packages table: table ]) ifNil: [ false ].
	"a package registered or unregistered by another process while packages was read may be missing from the index, or be in it. No process switch from this check to the installation"
	(Changes == changes and: [ Tally = packages size ]) ifFalse: [
		self flush.
		^ nil ].
	Changes := changes + 2.
	Hooks := hooks.
	Index := index.
	^ index == false ifFalse: [ index ]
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

{ #category : 'lookup' }
VMPrimitivePackageOverrides class >> indexedPackageMatchingExtensionName: aString in: packages [
	"What PackageOrganizer>>#packageMatchingExtensionName: answers for aString (a ByteString or a ByteSymbol) when packages, the dictionary of packages of the organizer, has no package under aString asSymbol, as the index answers it: the package whose name is aString ignoring the case; else the package whose name followed by a $- begins aString ignoring the case, the longest; else nil. Or myself when the index cannot answer: when packages is not the dictionary the index is about (takesIndex:from:), when there is no index (indexFor:), when two packages have the name of the answer ignoring the case (Pharo's code answers the first one it meets), and when another process changed the index or the dictionary it is about during the lookup (Changes moved). No block of mine returns from this method, so that the lookup costs no more than in Pharo's code"

	| weak index changes table folded entry dash position |
	weak := Packages.
	(weak notNil and: [ (weak at: 1) == packages ]) ifFalse: [
		(self takesIndex: packages from: weak) ifTrue: [ self reset: packages ].
		^ self ].
	index := self indexFor: packages.
	"read with the index, before any message: indexFor: checked them, and another process may change them"
	changes := Changes.
	table := Table.
	index ifNil: [ ^ self ].
	table ifNil: [ ^ self ].
	folded := (self foldCase: aString table: table) ifNil: [ ^ self ].
	entry := index at: folded ifAbsent: [ nil ].
	"each entry is used only when no change of the index was counted since it was found usable"
	Changes == changes ifFalse: [ ^ self ].
	entry ifNotNil: [ ^ self packageAt: entry in: packages ].
	"a name followed by a $- that begins aString: the longest first; an empty name is never chosen"
	dash := Character value: (table at: $- asInteger + 1).
	position := folded size.
	[ position > 1 ] whileTrue: [
		(folded at: position) == dash ifTrue: [
			entry := index at: (folded copyFrom: 1 to: position - 1) ifAbsent: [ nil ].
			Changes == changes ifFalse: [ ^ self ].
			entry ifNotNil: [ ^ self packageAt: entry in: packages ] ].
		position := position - 1 ].
	^ nil
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> keepsIndex [
	"Whether the index is built and its dictionary was not collected: lookups in other dictionaries then leave it (takesIndex:from:)"

	| index weak |
	index := Index.
	weak := Packages.
	^ (index notNil and: [ index ~~ false ]) and: [ weak notNil and: [ (weak at: 1) notNil ] ]
]

{ #category : 'class initialization' }
VMPrimitivePackageOverrides class >> initialize [
	"The index is dropped (and Changes counts from 0 or from where it was): while the switch was nil (before my package was loaded again), the overrides did not keep it up to date"

	self flush.
	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'hooks' }
VMPrimitivePackageOverrides class >> package: aPackage registeredIn: packages [
	"Sent by PackageOrganizer>>#basicRegisterPackage: before it puts aPackage in packages, its dictionary of packages, under the name of aPackage: when the index is about packages, the name is added to it, unless a package is already registered under that name; the index is dropped when the name is not a ByteSymbol, or aPackage not a Package or an UndefinedPackage, or packages was changed by another method, or the index could not be built (the new package may let it be built), or another process changed the index or the dictionary it is about (Changes) since this method began or while it updated the index"

	| changes weak index name folded entry new |
	changes := Changes.
	weak := Packages.
	(weak notNil and: [ (weak at: 1) == packages ]) ifFalse: [ ^ self ].
	changes ifNil: [ ^ self flush ].
	index := Index.
	(Tally = packages size and: [ index ~~ false and: [ aPackage class == Package or: [ aPackage class == UndefinedPackage ] ] ]) ifFalse: [ ^ self flush ].
	name := aPackage name.
	name class == ByteSymbol ifFalse: [ ^ self flush ].
	index ifNil: [
		"the index is not built: only the size is followed"
		(packages includesKey: name) ifTrue: [
			Changes == changes ifFalse: [ ^ self flush ].
			^ self ].
		"no process switch from this check to the count"
		(Changes == changes and: [ (changes bitAnd: 1) = 0 ]) ifFalse: [ ^ self flush ].
		Changes := changes + 2.
		Tally := Tally + 1.
		^ self ].
	folded := (self foldCase: name table: Table) ifNil: [ ^ self flush ].
	entry := index at: folded ifAbsent: [ nil ].
	"a package replaced by another under its name: the index holds the name already"
	(entry == name or: [ entry isArray and: [ entry identityIncludes: name ] ]) ifTrue: [
		Changes == changes ifFalse: [ ^ self flush ].
		^ self ].
	new := entry
		       ifNil: [ name ]
		       ifNotNil: [
			       entry isSymbol
				       ifTrue: [ { entry. name } ]
				       ifFalse: [ entry copyWith: name ] ].
	"no process switch from this check to the count, which stays odd while the index is updated"
	(Changes == changes and: [ (changes bitAnd: 1) = 0 ]) ifFalse: [ ^ self flush ].
	Changes := changes + 1.
	Tally := Tally + 1.
	index at: folded put: new.
	"another process changed the index meanwhile: it may have lost this change, or this change its own"
	Changes == (changes + 1) ifFalse: [ ^ self flush ].
	Changes := changes + 2
]

{ #category : 'hooks' }
VMPrimitivePackageOverrides class >> package: aPackage unregisteredFrom: packages [
	"Sent by PackageOrganizer>>#basicUnregisterPackage: before it removes the name of aPackage from packages, its dictionary of packages: when the index is about packages and the name is there, the name is removed from the index; the index is dropped when aPackage is not a Package or an UndefinedPackage, or packages was changed by another method, or the index could not be built, or another process changed the index or the dictionary it is about (Changes) since this method began or while it updated the index"

	| changes weak index name folded entry rest |
	changes := Changes.
	weak := Packages.
	(weak notNil and: [ (weak at: 1) == packages ]) ifFalse: [ ^ self ].
	changes ifNil: [ ^ self flush ].
	index := Index.
	(Tally = packages size and: [ index ~~ false and: [ aPackage class == Package or: [ aPackage class == UndefinedPackage ] ] ]) ifFalse: [ ^ self flush ].
	name := aPackage name.
	index ifNil: [
		"the index is not built: only the size is followed"
		(packages includesKey: name) ifFalse: [
			Changes == changes ifFalse: [ ^ self flush ].
			^ self ].
		"no process switch from this check to the count"
		(Changes == changes and: [ (changes bitAnd: 1) = 0 ]) ifFalse: [ ^ self flush ].
		Changes := changes + 2.
		Tally := Tally - 1.
		^ self ].
	"the keys are ByteSymbols while the index is built"
	name class == ByteSymbol ifFalse: [ ^ self flush ].
	folded := (self foldCase: name table: Table) ifNil: [ ^ self flush ].
	entry := index at: folded ifAbsent: [ nil ].
	"a name that is not in the index is not a key of packages"
	(entry == name or: [ entry isArray and: [ entry identityIncludes: name ] ]) ifFalse: [
		Changes == changes ifFalse: [ ^ self flush ].
		^ self ].
	"nil: the entry is removed"
	rest := entry == name ifFalse: [ entry reject: [ :each | each == name ] ].
	(rest notNil and: [ rest size = 1 ]) ifTrue: [ rest := rest first ].
	"no process switch from this check to the count, which stays odd while the index is updated"
	(Changes == changes and: [ (changes bitAnd: 1) = 0 ]) ifFalse: [ ^ self flush ].
	Changes := changes + 1.
	Tally := Tally - 1.
	rest
		ifNil: [ index removeKey: folded ]
		ifNotNil: [ index at: folded put: rest ].
	"another process changed the index meanwhile: it may have lost this change, or this change its own"
	Changes == (changes + 1) ifFalse: [ ^ self flush ].
	Changes := changes + 2
]

{ #category : 'lookup' }
VMPrimitivePackageOverrides class >> packageAt: entry in: packages [
	"The package of packages named entry (a name of the index), or myself when Pharo's code must answer: when entry is the Array of the names that map to the same characters"

	entry isSymbol ifFalse: [ ^ self ].
	^ (packages at: entry ifAbsent: [ nil ]) ifNil: [ self ]
]

{ #category : 'lookup' }
VMPrimitivePackageOverrides class >> packageMatchingExtensionName: aString in: packages [
	"Sent by the override of PackageOrganizer>>#packageMatchingExtensionName: of an earlier version of my package, while this version is loaded over it: myself, so that Pharo's code answers"

	^ self
]

{ #category : 'lookup' }
VMPrimitivePackageOverrides class >> packageMatchingExtensionName: aString in: packages of: anOrganizer [
	"What PackageOrganizer>>#packageMatchingExtensionName: answers for aString when anOrganizer, a PackageOrganizer that is not of a subclass, has packages as its dictionary of packages: the package under aString asSymbol, which Pharo's code looks up first; else, when packages has more than two packages, what the index answers (indexedPackageMatchingExtensionName:in:); else what Pharo's code answers from there on (pharoPackageMatchingExtensionName:in:), so that the key is not looked up twice. Or myself, so that Pharo's code answers, when aString is not a ByteString or a ByteSymbol.
	A ByteString is not made a Symbol: Symbol class>>#findInterned: answers the Symbol of its characters that String>>#asSymbol would answer, when there is one, without the critical section of Symbol class>>#intern: in Pharo 15 (in the WebAssembly VM, asSymbol of a String took longer than the rest of a lookup), and without making a new Symbol, which would be the key of no package"

	| symbol weak index answer |
	(aString class == ByteString or: [ aString class == ByteSymbol ]) ifFalse: [ ^ self ].
	symbol := aString class == ByteSymbol
		          ifTrue: [ aString ]
		          ifFalse: [ Symbol findInterned: aString ].
	symbol ifNotNil: [ (packages at: symbol ifAbsent: [ nil ]) ifNotNil: [ :package | ^ package ] ].
	"two packages or fewer (a PackageOrganizer new holds one, the UndefinedPackage): Pharo's code costs no more than the index there, which they never get"
	packages size < 3 ifTrue: [ ^ self pharoPackageMatchingExtensionName: aString in: anOrganizer ].
	"another dictionary than the one of a built index that is kept (takesIndex:from: would answer false): Pharo's code, without more messages"
	weak := Packages.
	index := Index.
	(weak notNil and: [ index notNil and: [ index ~~ false and: [ (weak at: 1) ~~ packages and: [ (weak at: 1) notNil ] ] ] ]) ifTrue: [
		^ self pharoPackageMatchingExtensionName: aString in: anOrganizer ].
	answer := self indexedPackageMatchingExtensionName: aString in: packages.
	answer == self ifFalse: [ ^ answer ].
	^ self pharoPackageMatchingExtensionName: aString in: anOrganizer
]

{ #category : 'hooks' }
VMPrimitivePackageOverrides class >> packageRenamed: aPackage [
	"Sent by Package>>#name: before it changes the name of aPackage, when aPackage has one (a new package is in no dictionary under its name): the index is dropped when aPackage is registered under its name in the dictionary the index is about (Package>>#renameTo: unregisters it first, and registers it again after), and when the index could not be built (the new name may make the keys the names of their packages again)"

	Index == false ifTrue: [ ^ self flush ].
	Packages ifNotNil: [ :weak |
		(weak at: 1) ifNotNil: [ :packages | (packages at: aPackage name ifAbsent: [ nil ]) == aPackage ifTrue: [ self flush ] ] ]
]

{ #category : 'lookup' }
VMPrimitivePackageOverrides class >> pharoPackageMatchingExtensionName: anExtensionName in: anOrganizer [
	"What Pharo's code of PackageOrganizer>>#packageMatchingExtensionName: answers for anExtensionName in anOrganizer, a PackageOrganizer that is not of a subclass, when the dictionary of anOrganizer has no package under anExtensionName asSymbol: that code from there on, with the same messages to anOrganizer. PackageOrganizer>>#packageNamed:ifPresent:, which that code sends first, then compares the name of each package with anExtensionName ignoring the case"

	| tmpPackageName |
	anOrganizer packagesDo: [ :each | (each name sameAs: anExtensionName) ifTrue: [ ^ each ] ].
	tmpPackageName := ''.
	anOrganizer packageNames do: [ :aSymbol |
		(anExtensionName beginsWith: aSymbol asString , '-' caseSensitive: false) ifTrue: [ "we keep the longest package name found"
			aSymbol size > tmpPackageName size ifTrue: [ tmpPackageName := aSymbol ] ] ].
	^ tmpPackageName = ''
		  ifTrue: [ nil ]
		  ifFalse: [ anOrganizer packageNamed: tmpPackageName ]
]

{ #category : 'primitives' }
VMPrimitivePackageOverrides class >> primTranslate: aByteString from: start to: stop table: table [
	"Not nil (myself) when the bytes start to stop of aByteString have been replaced by the bytes of table (a ByteArray of 256) at their value plus one; nil, aByteString unchanged, when the primitive failed (MiscPrimitivePlugin, the primitive of ByteString class>>#translate:from:to:table:)"

	<primitive: 'primitiveTranslateStringWithTable' module: 'MiscPrimitivePlugin'>
	^ nil
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> reset: packages [
	"packages becomes the dictionary the index is about, without an index: the next lookup in it builds the index. The values are computed first and then assigned, so that no other process runs in between"

	| weak size table |
	weak := WeakArray with: packages.
	size := packages size.
	table := String caseInsensitiveOrderForPackageOverrides.
	Changes := ((Changes ifNil: [ 0 ]) bitOr: 1) + 1.
	Index := nil.
	Hooks := nil.
	Packages := weak.
	Tally := size.
	Table := table.
	Candidate := nil
]

{ #category : 'index' }
VMPrimitivePackageOverrides class >> takesIndex: packages from: weak [
	"Whether packages, a dictionary of packages that the index is not about (weak holds the one it is about, or is nil), becomes the one it is about (reset:): when there is none, when it was collected, when its index could not be built, and when its index is not built yet and packages is looked up for the second time since (Candidate holds the identity hash of the last dictionary looked up then). A built index is kept, so that lookups in other organizers between those in the organizer of the index do not build it again; and two organizers looked up in turn before an index is built do not take the index from each other at every lookup"

	| index hash |
	weak ifNil: [ ^ true ].
	(weak at: 1) ifNil: [ ^ true ].
	index := Index.
	index == false ifTrue: [ ^ true ].
	index ifNotNil: [ ^ false ].
	hash := packages identityHash.
	Candidate == hash ifTrue: [ ^ true ].
	Candidate := hash.
	^ false
]

{ #category : 'class initialization' }
VMPrimitivePackageOverrides class >> unload [
	"Sent when I am removed from the system (Class>>#removeFromSystem:, before the extension methods of my package are removed): the switch becomes nil, so that the overrides run Pharo's code and send none of the methods of my package, which are removed, then loaded again with me, before my initialize drops the index and sets the switch"

	(Smalltalk globals includesKey: #VMPrimitivePackageOverridesActive) ifTrue: [
		Smalltalk globals at: #VMPrimitivePackageOverridesActive put: nil ]
]
