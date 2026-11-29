"
I check the override of `PackageOrganizer>>#packageMatchingExtensionName:`, which looks names up in an index of the names of the packages (`VMPrimitivePackageOverrides class>>#packageMatchingExtensionName:in:`), and the overrides that keep the index up to date or drop it (`PackageOrganizer>>#basicRegisterPackage:`, `#basicUnregisterPackage:`, `Package>>#name:`). Every answer must be the very package, or nil, or the class of the error, that Pharo's code answers with `VMPrimitiveOverrides hidden: true`, each name asked twice, so that the second answer comes from the index when the first one built it: for the categories of the classes of the image and its extension protocols (with and without their `*`), for names made from the names of the packages (other cases, a `-` and parts after it, a `*` or a `-` before, a character more or less) and for random names; in organizers of my own (`PackageOrganizer new`, whose environment is a `VMPrimitiveOverridesEnvironment`) whose packages have names with common prefixes, names that differ only in their case, an empty name, names with characters of Latin-1; and after each change of their packages: added, removed, renamed, registered and unregistered, a registered package given another name by `Package>>#name:`, a package replaced under its name, and changes of the dictionary of packages that bypass these methods, or made while those methods are not the overrides (compiled without announcements). I also check that the index is kept up to date across changes instead of being built again, that the index of an organizer is kept while other organizers are looked up (and taken by them when it could not be built or its organizer was collected, or at their second lookup while it is not built yet), that an organizer of a subclass of PackageOrganizer that changes the methods Pharo's code sends gets Pharo's answers, that a package registered, unregistered or renamed by another process while the index is built, an index built again by another process while a method updates it, a name of the same entry registered by another process while a method updates that entry, and an index dropped or given to another organizer while a lookup uses it (the simulator runs one of them, and the other at a chosen step) leave no index that misses a name or holds a wrong one, and no lookup that fails or answers what Pharo's code answers neither before nor after the change, that it keeps no organizer alive, that a ByteString is looked up without being made a Symbol, that organizers of two packages or fewer get no index, that the switch `VMPrimitivePackageOverridesActive` follows `VMPrimitiveOverrides hidden:` and becomes nil when `VMPrimitivePackageOverrides` is removed, and that these packages need nothing of the other packages of the repository but `VMPrimitiveOverrides class>>#hidden`, so that loading an older version of those leaves them working. No plugin is needed.
"
Class {
	#name : 'VMPrimitiveOverridesPackageTest',
	#superclass : 'TestCase',
	#instVars : [
		'organizer'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> answerOf: aName in: anOrganizer [
	"The package or nil that anOrganizer answers for aName, or the class of the error it signals"

	^ [ anOrganizer packageMatchingExtensionName: aName ]
		  on: Error
		  do: [ :error | error return: error class ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> assertSameAnswersFor: names in: anOrganizer [
	"Each of names, asked twice of anOrganizer, is answered the object that Pharo's code answers; the index of the names of the packages of anOrganizer is built (when its names allow it)"

	| first second pharo |
	first := names collect: [ :each | self answerOf: each in: anOrganizer ].
	second := names collect: [ :each | self answerOf: each in: anOrganizer ].
	pharo := self pharo: [ names collect: [ :each | self answerOf: each in: anOrganizer ] ].
	names doWithIndex: [ :each :index |
		self assert: (first at: index) == (pharo at: index) description: [ 'first answer for ' , each printString ].
		self assert: (second at: index) == (pharo at: index) description: [ 'second answer for ' , each printString ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> change: aBlock names: names [
	"The answers for names after aBlock, which changes the packages of my organizer once its index of names is built, are Pharo's"

	self assertSameAnswersFor: names in: organizer.
	aBlock value.
	self assertSameAnswersFor: names in: organizer
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> indexOf: anOrganizer [
	"The index of the names of the packages of anOrganizer, or nil"

	| pool |
	pool := VMPrimitivePackageOverrides classPool.
	^ (pool at: #Packages) ifNotNil: [ :weak |
		  (weak at: 1) == (anOrganizer instVarNamed: #packages) ifTrue: [
			  (pool at: #Index) ifNotNil: [ :index | index == false ifFalse: [ index ] ] ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> namesFrom: packageNames random: random [
	"Names made from packageNames: themselves, in other cases, with parts after a $-, a $* or a $- before, a character more or less; then random names of the characters of packageNames"

	| names alphabet |
	names := OrderedCollection new.
	packageNames do: [ :name |
		| flipped |
		flipped := String streamContents: [ :stream |
			           name do: [ :each |
				           stream nextPut: (random next < 0.5
						            ifTrue: [ each asUppercase ]
						            ifFalse: [ each asLowercase ]) ] ].
		names
			add: name;
			add: name asString;
			add: name asUppercase;
			add: name asLowercase;
			add: flipped;
			add: name , '-';
			add: name , '-X';
			add: flipped , '-x-Y';
			add: name , '--';
			add: name , '-' , name;
			add: '-' , name;
			add: '*' , name;
			add: '*' , name , '-Tag';
			add: name , 'x';
			add: name , 'x-Tag';
			add: name allButLast;
			add: name allButLast , '-Tag' ].
	alphabet := (packageNames inject: '-*' into: [ :all :each | all , each ]) asSet asArray.
	300 timesRepeat: [
		| size |
		size := (random nextInteger: 14) - 1.
		names add: ((1 to: size) collect: [ :each | alphabet atRandom: random ] as: String) ].
	^ names asArray
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> organizerWith: packageNames [
	"A new PackageOrganizer of my own environment, with packages of packageNames registered (also those that addPackage: refuses: two names that differ in their case, a lowercase first letter)"

	| anOrganizer |
	anOrganizer := PackageOrganizer new.
	anOrganizer environment: VMPrimitiveOverridesEnvironment new.
	packageNames do: [ :each | anOrganizer basicRegisterPackage: (Package named: each organizer: anOrganizer) ].
	^ anOrganizer
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> pharo: aBlock [
	"The value of aBlock with Pharo's code"

	| hidden |
	hidden := VMPrimitiveOverrides hidden.
	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: hidden ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> put: aMethod at: selector [
	"aMethod becomes the method of PackageOrganizer for selector, without announcements and without a change of the sources, as compileSilently: would install it"

	PackageOrganizer methodDict at: selector put: aMethod.
	selector flushCache
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> prefixNames [

	^ #( 'Foo' 'Foo-Bar' 'Foo-Bar-Baz' 'Foo-Barx' 'FooBar' 'Fo' 'Bar' 'Bar-Foo' 'Kernel' 'Kernel-Tests' 'Kernel-Tests-Extras' 'K' 'K-K' 'A-B-C-D-E' 'A-B' 'A' 'Zork-' 'Zork' )
]

{ #category : 'running' }
VMPrimitiveOverridesPackageTest >> setUp [

	super setUp.
	"the index of another organizer, built before, would be kept"
	VMPrimitivePackageOverrides flush.
	organizer := self organizerWith: self prefixNames
]

{ #category : 'running' }
VMPrimitiveOverridesPackageTest >> tearDown [

	VMPrimitivePackageOverrides flush.
	super tearDown
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testAmbiguousNames [
	"Two packages whose names differ only in their case: Pharo's code answers the first one it meets, and answers every name for which they matter; the other names come from the index"

	| names |
	organizer := self organizerWith: #( 'Foo' 'FOO' 'foo-Bar' 'Foo-BAR' 'Foo-Bar-Baz' 'Bar' 'Qux-Quux' 'QUX-quux' 'Qux' ).
	names := self namesFrom: #( 'Foo' 'Foo-Bar' 'Foo-Bar-Baz' 'Bar' 'Qux' 'Qux-Quux' 'Zork' ) random: (Random seed: 1129).
	self assertSameAnswersFor: names in: organizer.
	self assert: (self indexOf: organizer) notNil.
	self assert: (VMPrimitivePackageOverrides indexedPackageMatchingExtensionName: 'foo' in: (organizer instVarNamed: #packages)) == VMPrimitivePackageOverrides.
	self assert: (VMPrimitivePackageOverrides indexedPackageMatchingExtensionName: 'qux-quux-x' in: (organizer instVarNamed: #packages)) == VMPrimitivePackageOverrides.
	self assert: (VMPrimitivePackageOverrides indexedPackageMatchingExtensionName: 'bar-x' in: (organizer instVarNamed: #packages)) == (organizer packageNamed: #Bar).
	self assert: (VMPrimitivePackageOverrides indexedPackageMatchingExtensionName: 'foo-bar-baz-x' in: (organizer instVarNamed: #packages)) == (organizer packageNamed: #'Foo-Bar-Baz')
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testChangesOfPackages [
	"After each change of the packages, the answers are Pharo's: the index is dropped or not used"

	| names packages foo zork other |
	names := self namesFrom: self prefixNames , #( 'Quux' 'Foo-Quux' 'New' 'NEW-Tag' 'Quux-Tag' 'Renamed' ) random: (Random seed: 2026).
	packages := organizer instVarNamed: #packages.
	self change: [ organizer addPackage: 'Quux' ] names: names.
	self change: [ organizer addPackage: 'Foo-Quux' ] names: names.
	self change: [ organizer removePackage: 'Foo-Bar' ] names: names.
	self change: [ organizer renamePackage: 'Foo-Bar-Baz' to: 'Foo-Bar' ] names: names.
	self change: [ organizer renamePackage: 'Kernel' to: 'Renamed' ] names: names.
	self change: [ organizer renamePackage: 'Renamed' to: 'Kernel' ] names: names.
	self change: [ organizer basicUnregisterPackage: (organizer packageNamed: 'Fo') ] names: names.
	self change: [ organizer basicRegisterPackage: (Package named: 'Fo' organizer: organizer) ] names: names.
	"a package replaced by another of the same name"
	foo := organizer packageNamed: 'Foo'.
	self change: [ organizer basicRegisterPackage: (Package named: 'Foo' organizer: organizer) ] names: names.
	self deny: (organizer packageMatchingExtensionName: 'foo-x') == foo.
	"a registered package given another name, then its name back"
	zork := organizer packageNamed: 'Zork'.
	self change: [ zork name: 'New' ] names: names.
	self assert: (self indexOf: organizer) isNil.
	self change: [ zork name: 'Zork' ] names: names.
	self assert: (self indexOf: organizer) notNil.
	"changes of the dictionary that bypass the methods of the organizer: its size, then the dictionary itself"
	other := Package named: 'Quux-Tag' organizer: organizer.
	self change: [ packages at: #'Quux-Tag' put: other ] names: names.
	self assert: (organizer packageMatchingExtensionName: 'quux-tag-x') == other.
	self change: [ packages removeKey: #'Quux-Tag' ] names: names.
	self assert: (organizer packageMatchingExtensionName: 'quux-tag-x') == (organizer packageNamed: 'Quux').
	self change: [ organizer instVarNamed: #packages put: (packages copy removeKey: #Bar; at: #'NEW-Tag' put: other; yourself) ] names: names.
	self assert: (organizer packageMatchingExtensionName: 'new-tag-x') == other.
	self change: [ organizer instVarNamed: #packages put: packages ] names: names.
	self assert: (self indexOf: organizer) notNil.
	"a package registered twice under its name, then given another name: a key that is not the name of its package"
	self change: [ organizer basicRegisterPackage: (Package named: 'Other' organizer: organizer); basicRegisterPackage: (Package named: 'Other' organizer: organizer) ] names: names.
	self change: [ (organizer packageNamed: 'Other') name: 'NEW' ] names: names.
	self assert: (self indexOf: organizer) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testEmptyName [
	"A package whose name is empty (Package>>#name: refuses it): Pharo's code never chooses it for a name that begins with a $-"

	| empty |
	empty := Package named: 'Empty' organizer: organizer.
	empty instVarNamed: #name put: #''.
	organizer basicRegisterPackage: empty.
	self assertSameAnswersFor: #( '-' '--' '-Foo' '-foo-Bar' '' '-Kernel-Tests' 'Foo-' '*-' ) in: organizer.
	self assert: (self indexOf: organizer) notNil.
	self assert: (organizer packageMatchingExtensionName: '-Foo') isNil.
	self assert: (organizer packageMatchingExtensionName: '') == empty
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testHooks [
	"The methods that keep the index up to date are the overrides, in the packages of the lookup of packages, and the index is built from them; the lookups of the methods of classes keep their checks"

	self assert: (VMPrimitivePackageOverrides hooksAreOverrides: VMPrimitivePackageOverrides hooks).
	self assert: (PackageOrganizer >> #packageMatchingExtensionName:) package name equals: 'VM-Plugins-Primitives-Overrides-Packages'.
	self assert: (PackageOrganizer >> #basicRegisterPackage:) package name equals: 'VM-Plugins-Primitives-Overrides-Packages'.
	self assert: (PackageOrganizer >> #basicUnregisterPackage:) package name equals: 'VM-Plugins-Primitives-Overrides-Packages'.
	self assert: ((Package >> #name:) package name beginsWith: 'VM-Plugins-Primitives-Overrides-Packages-Pharo1').
	self assert: (VMPrimitivePackageOverrides hookSelectors allSatisfy: [ :each | (PackageOrganizer includesSelector: each) or: [ Package includesSelector: each ] ]).
	VMPrimitiveOverrides hasLookup ifTrue: [ self assert: VMPrimitiveOverrides lookupChecks notNil ]
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testImageNames [
	"The categories of the classes of the image, its extension protocols, names made from the names of its packages and random names"

	| names packageNames random |
	self timeLimit: 300 seconds.
	names := Set new.
	Smalltalk allClassesAndTraits do: [ :each |
		names add: each category.
		each protocols , each class protocols do: [ :protocol |
			(protocol name beginsWith: '*') ifTrue: [
				names
					add: protocol name;
					add: (protocol name copyWithout: $*) ] ] ].
	random := Random seed: 20261129.
	packageNames := PackageOrganizer default packageNames asSortedCollection asArray.
	packageNames := (1 to: packageNames size by: 9) collect: [ :index | packageNames at: index ].
	names addAll: (self namesFrom: packageNames random: random).
	names := names asArray.
	self assertSameAnswersFor: names in: PackageOrganizer default.
	self assert: (self indexOf: PackageOrganizer default) notNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testIndexBuiltAtSecondLookup [
	"Pharo's code answers the first lookup in an organizer of a name that is not the name of a package, and the second one builds the index; a lookup of the name of a package, or with VMPrimitiveOverrides hidden, does not count. The index is then kept up to date when packages are added and removed. Lookups in another organizer leave it, and build none; once it is dropped, the second lookup in the other organizer builds its own"

	| index other |
	organizer addPackage: 'Quux'.
	self assert: (self indexOf: organizer) isNil.
	self assert: (organizer packageMatchingExtensionName: 'Quux') == (organizer packageNamed: 'Quux').
	self pharo: [ organizer packageMatchingExtensionName: 'quux-x' ].
	self assert: (self indexOf: organizer) isNil.
	self assert: (organizer packageMatchingExtensionName: 'quux-x') == (organizer packageNamed: 'Quux').
	self assert: (self indexOf: organizer) isNil.
	organizer addPackage: 'Quux2'.
	self assert: (organizer packageMatchingExtensionName: 'quux-y') == (organizer packageNamed: 'Quux').
	index := self indexOf: organizer.
	self assert: index notNil.
	organizer removePackage: 'Quux'.
	self assert: (self indexOf: organizer) == index.
	self assert: (organizer packageMatchingExtensionName: 'quux-x') isNil.
	organizer addPackage: 'Quux'.
	self assert: (organizer packageMatchingExtensionName: 'quux-x') == (organizer packageNamed: 'Quux').
	self assert: (self indexOf: organizer) == index.
	other := self organizerWith: #( 'Quux' 'Quux-Tag' ).
	3 timesRepeat: [
		self assert: (other packageMatchingExtensionName: 'quux-x') == (other packageNamed: 'Quux').
		self assert: (other packageMatchingExtensionName: 'Quux') == (other packageNamed: 'Quux').
		self assert: (self indexOf: organizer) == index.
		self assert: (self indexOf: other) isNil.
		self assert: (organizer packageMatchingExtensionName: 'quux-x') == (organizer packageNamed: 'Quux').
		self assert: (self indexOf: organizer) == index ].
	VMPrimitivePackageOverrides flush.
	self assert: (other packageMatchingExtensionName: 'quux-x') == (other packageNamed: 'Quux').
	self assert: (self indexOf: other) isNil.
	self assert: (other packageMatchingExtensionName: 'quux-x') == (other packageNamed: 'Quux').
	self deny: (self indexOf: other) isNil.
	self assert: (organizer packageMatchingExtensionName: 'quux-x') == (organizer packageNamed: 'Quux').
	self assert: (self indexOf: organizer) isNil.
	self deny: (self indexOf: other) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testLatin1Names [
	"Names with characters of Latin-1, which CaseInsensitiveOrder maps as the comparisons do; and WideStrings, which Pharo's code answers"

	| names |
	organizer := self organizerWith: #( 'Café' 'CAFÉ-Crème' 'Straße' 'ÿes' 'µ-Units' 'Æther-Ø' 'Naïve-x' ).
	names := (self namesFrom: #( 'Café' 'CAFÉ-Crème' 'Straße' 'ÿes' 'µ-Units' 'Æther-Ø' 'Naïve-x' ) random: (Random seed: 77)) asOrderedCollection.
	names addAll: #( 'café' 'CAFé' 'cafe' 'CAFÉ-CRÈME-x' 'straße-x' 'STRASSE' 'ŸES' 'ÿES-x' 'Μ-units-x' 'µ-UNITS-x' 'æther-ø-x' 'ÆTHER-Ø' ).
	names addAll: ((names first: 40) , #( 'Café' 'ÿes-x' ) collect: [ :each | each asWideString ]).
	names add: 'Café-Ω'; add: 'Ω'; add: 'µ-Units-Ω'.
	self assertSameAnswersFor: names asArray in: organizer.
	self assert: (self indexOf: organizer) notNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testMethodChangeDropsIndex [
	"A method that keeps the index up to date, compiled again (here with its own source), makes the next lookup build the index again: the new method may not keep it"

	#( #basicRegisterPackage: #basicUnregisterPackage: ) do: [ :selector |
		| method index |
		self assertSameAnswersFor: #( 'foo-x' 'kernel-tests-x' ) in: organizer.
		index := self indexOf: organizer.
		self assert: index notNil.
		method := PackageOrganizer >> selector.
		PackageOrganizer compile: method sourceCode classified: method protocolName.
		self assertSameAnswersFor: #( 'foo-x' 'kernel-tests-x' ) in: organizer.
		self deny: (self indexOf: organizer) isNil.
		self deny: (self indexOf: organizer) == index ].
	self assertSameAnswersFor: #( 'foo-x' 'kernel-tests-x' ) in: organizer.
	self assert: (self indexOf: organizer) notNil.
	Package compile: (Package >> #name:) sourceCode classified: (Package >> #name:) protocolName.
	self assert: (organizer packageMatchingExtensionName: 'foo-x') == (organizer packageNamed: 'Foo').
	self assert: (VMPrimitivePackageOverrides hooksAreOverrides: VMPrimitivePackageOverrides hooks).
	self assert: VMPrimitivePackageOverrides hooksAreUnchanged
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testOtherArguments [
	"Symbols, WideStrings, Texts and objects that are not strings: the answers or the errors of Pharo's code"

	self assertSameAnswersFor: { #Foo. #'foo-bar'. #'FOO-BAR-BAZ-x'. 'foo-bar' asWideString. 'Foo-Bar-Ω'. 'foo-bar' asText. 'Foo' asText. nil. 42. #( 1 2 ). $F } in: organizer.
	self assertSameAnswersFor: { #Kernel. #'kernel-x'. 'kernel-tests-x' asWideString. nil. 3.5 } in: PackageOrganizer default
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testSimilarPrefixes [
	"Packages whose names begin with the names of others: the longest name followed by a $- is chosen"

	self assertSameAnswersFor: (self namesFrom: self prefixNames random: (Random seed: 42)) in: organizer.
	self assert: (self indexOf: organizer) notNil.
	self assert: (organizer packageMatchingExtensionName: 'foo-bar-baz-qux') == (organizer packageNamed: 'Foo-Bar-Baz').
	self assert: (organizer packageMatchingExtensionName: 'FOO-BAR-x') == (organizer packageNamed: 'Foo-Bar').
	self assert: (organizer packageMatchingExtensionName: 'foobar-x') == (organizer packageNamed: 'FooBar').
	self assert: (organizer packageMatchingExtensionName: 'Foo-Barxy') == (organizer packageNamed: 'Foo').
	self assert: (organizer packageMatchingExtensionName: 'zork--') == (organizer packageNamed: 'Zork-').
	self assert: (organizer packageMatchingExtensionName: 'Fooo') isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testTwoOrganizers [
	"Lookups in two organizers in turn: each answer is Pharo's for its organizer"

	| names default |
	names := self namesFrom: #( 'Foo' 'Kernel' 'Kernel-Tests' 'Collections-Strings' 'Bar-Foo' ) random: (Random seed: 7).
	default := PackageOrganizer default.
	3 timesRepeat: [
		self assertSameAnswersFor: names in: organizer.
		self assertSameAnswersFor: names in: default ].
	names do: [ :each |
		self assert: (self answerOf: each in: organizer) == (self pharo: [ self answerOf: each in: organizer ]).
		self assert: (self answerOf: each in: default) == (self pharo: [ self answerOf: each in: default ]) ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> overridesOfPackages [
	"The overrides of the lookup of packages of this image"

	^ {
		  (PackageOrganizer >> #packageMatchingExtensionName:).
		  (PackageOrganizer >> #basicRegisterPackage:).
		  (PackageOrganizer >> #basicUnregisterPackage:).
		  (Package >> #name:) }
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testHooksChangedSilently [
	"PackageOrganizer>>#basicRegisterPackage: and #basicUnregisterPackage: replaced by Pharo's code without announcements (as compileSilently: does), then a package renamed, which leaves the size of the dictionary as it was: the index is not used, and the answers are Pharo's; with the overrides back, the index is built again"

	| names register unregister |
	names := self namesFrom: #( 'Kernel' 'Renamed' 'Foo' ) random: (Random seed: 5).
	self assertSameAnswersFor: names in: organizer.
	self assert: (self indexOf: organizer) notNil.
	register := PackageOrganizer >> #basicRegisterPackage:.
	unregister := PackageOrganizer >> #basicUnregisterPackage:.
	[
	self put: (PackageOrganizer compiler compile: 'basicRegisterPackage: aPackage
	^ packages at: aPackage name asSymbol put: aPackage') at: #basicRegisterPackage:.
	self put: (PackageOrganizer compiler compile: 'basicUnregisterPackage: aPackage
	^ packages removeKey: aPackage name ifAbsent: [  ]') at: #basicUnregisterPackage:.
	self deny: VMPrimitivePackageOverrides hooksAreUnchanged.
	organizer renamePackage: 'Kernel' to: 'Renamed'.
	self assertSameAnswersFor: names in: organizer.
	self assert: (self indexOf: organizer) isNil ] ensure: [
		self put: register at: #basicRegisterPackage:.
		self put: unregister at: #basicUnregisterPackage: ].
	self assert: (PackageOrganizer >> #basicRegisterPackage:) == register.
	self assertSameAnswersFor: names in: organizer.
	self assert: (self indexOf: organizer) notNil.
	organizer renamePackage: 'Renamed' to: 'Kernel'.
	self assertSameAnswersFor: names in: organizer.
	self assert: (self indexOf: organizer) notNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testIndexKeptUpToDate [
	"Packages added, removed, renamed, registered and unregistered, also with names that differ only in their case from others and packages replaced under their name: the index is updated, not built again, and the answers are Pharo's"

	| names index packages |
	names := self namesFrom: self prefixNames , #( 'Quux' 'QUUX' 'Foo-Quux' 'FOO-quux' 'Renamed' 'Kernel-tests' ) random: (Random seed: 99).
	packages := organizer instVarNamed: #packages.
	self assertSameAnswersFor: names in: organizer.
	index := self indexOf: organizer.
	self assert: index notNil.
	{
		[ organizer addPackage: 'Quux' ].
		[
		organizer basicRegisterPackage: (Package named: 'QUUX' organizer: organizer).
		self assert: (VMPrimitivePackageOverrides indexedPackageMatchingExtensionName: 'quux-x' in: packages) == VMPrimitivePackageOverrides ].
		[ organizer addPackage: 'Foo-Quux' ].
		[ organizer basicRegisterPackage: (Package named: 'FOO-quux' organizer: organizer) ].
		[ organizer basicRegisterPackage: (Package named: 'Kernel-tests' organizer: organizer) ].
		[
		organizer basicUnregisterPackage: (organizer packageNamed: #QUUX).
		self assert: (VMPrimitivePackageOverrides indexedPackageMatchingExtensionName: 'quux-x' in: packages) == (organizer packageNamed: #Quux) ].
		[ organizer removePackage: 'Kernel-Tests' ].
		[ organizer renamePackage: 'Foo-Bar' to: 'Renamed' ].
		[ organizer renamePackage: 'Renamed' to: 'Foo-Bar' ].
		[ organizer basicRegisterPackage: (Package named: 'Foo' organizer: organizer) ].
		[ organizer basicUnregisterPackage: (Package named: 'Absent' organizer: organizer) ].
		[
		organizer
			basicUnregisterPackage: (organizer packageNamed: #'FOO-quux');
			basicUnregisterPackage: (organizer packageNamed: #'Foo-Quux').
		self assert: (VMPrimitivePackageOverrides indexedPackageMatchingExtensionName: 'foo-quux-x' in: packages) == (organizer packageNamed: #Foo) ].
		[ organizer removePackage: 'Quux' ] } do: [ :change |
		change value.
		self assertSameAnswersFor: names in: organizer.
		self assert: (self indexOf: organizer) == index ]
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testNoOrganizerKept [
	"The index holds names only, and its dictionary in a WeakArray: an organizer whose index was built is collected once nothing else refers to it, as with Pharo's code"

	| weak |
	weak := WeakArray with: (self organizerWith: self prefixNames).
	self assertSameAnswersFor: #( 'foo-x' 'kernel-tests-x' 'Zork-' 'zork' ) in: (weak at: 1).
	self assert: (self indexOf: (weak at: 1)) notNil.
	Smalltalk garbageCollect.
	self assert: (weak at: 1) isNil.
	"the index of a collected organizer is not kept: another organizer gets its own"
	self assertSameAnswersFor: #( 'foo-x' 'kernel-tests-x' 'Zork-' 'zork' ) in: organizer.
	self assert: (self indexOf: organizer) notNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testPackagesStandAlone [
	"The overrides of the lookup of packages and the methods they send are in packages of their own, which no older version of BaselineOfVMPluginsPrimitives names, and need nothing of the other packages of the repository but VMPrimitiveOverrides class>>#hidden: loading an older version of those (which removes what it does not have) leaves packages working"

	| ownPackages otherPackages |
	ownPackages := PackageOrganizer default packages select: [ :package | package name beginsWith: 'VM-Plugins-Primitives-Overrides-Packages' ].
	self assert: ownPackages size equals: 3.
	otherPackages := PackageOrganizer default packages select: [ :package |
		                 (package name beginsWith: 'VM-Plugins-Primitives') and: [ (ownPackages includes: package) not ] ].
	self overridesOfPackages do: [ :method | self assert: (ownPackages includes: method package) ].
	ownPackages do: [ :package |
		package methods do: [ :method |
			"the messages sent: none is implemented only by the other packages of the repository"
			method messages do: [ :selector |
				| implementors |
				implementors := selector implementors.
				(implementors notEmpty and: [ implementors allSatisfy: [ :each | otherPackages includes: each package ] ]) ifTrue: [
					self
						assert: (selector == #hidden and: [ method methodClass == VMPrimitivePackageOverrides class ])
						description: method printString , ' sends ' , selector printString , ', which only the other packages implement' ] ].
			"the classes referred to: none is of the other packages but VMPrimitiveOverrides, for #hidden"
			method literals do: [ :literal |
				(literal isVariableBinding and: [ literal value isClass and: [ otherPackages includes: literal value package ] ]) ifTrue: [
					self
						assert: (literal value == VMPrimitiveOverrides and: [ method selector == #initialize ])
						description: method printString , ' refers to ' , literal value name ] ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testSwitch [
	"The overrides read the global variable VMPrimitivePackageOverridesActive, without a message (VMPrimitivePackageOverrides class>>#active answers it): it follows VMPrimitiveOverrides class>>#hidden:, VMPrimitivePackageOverrides class>>#initialize sets it and drops the index, and #unload, sent when the class is removed, makes it nil. While it is nil the overrides run Pharo's code and keep nothing up to date"

	VMPrimitiveOverrides hidden: true.
	self assert: VMPrimitivePackageOverrides active equals: false.
	VMPrimitiveOverrides hidden: false.
	self assert: VMPrimitivePackageOverrides active equals: true.
	self assertSameAnswersFor: #( 'foo-x' 'kernel-x' 'renamed-x' ) in: organizer.
	self assert: (self indexOf: organizer) notNil.
	[
	VMPrimitivePackageOverrides unload.
	self assert: VMPrimitivePackageOverrides active isNil.
	self assert: (Smalltalk globals includesKey: #VMPrimitivePackageOverridesActive).
	organizer renamePackage: 'Kernel' to: 'Renamed'.
	self assert: (organizer packageMatchingExtensionName: 'renamed-x') == (organizer packageNamed: 'Renamed').
	self assert: (organizer packageMatchingExtensionName: 'kernel-x') isNil.
	VMPrimitivePackageOverrides initialize.
	self assert: VMPrimitivePackageOverrides active equals: true.
	self assertSameAnswersFor: #( 'foo-x' 'kernel-x' 'renamed-x' ) in: organizer.
	self assert: (organizer packageMatchingExtensionName: 'renamed-x') == (organizer packageNamed: 'Renamed').
	VMPrimitiveOverrides hidden: true.
	VMPrimitivePackageOverrides
		unload;
		initialize.
	self assert: VMPrimitivePackageOverrides active equals: false ] ensure: [ VMPrimitiveOverrides hidden: false ].
	self assert: VMPrimitivePackageOverrides active equals: true.
	"each override reads the variable, and sends no message to read the switch"
	self overridesOfPackages do: [ :method |
		self assert: (method literals identityIncludes: (Smalltalk globals associationAt: #VMPrimitivePackageOverridesActive)).
		self deny: (method messages includes: #active) ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> assertIndexComplete: anOrganizer [
	"When the index of anOrganizer is built and its size is the size of the dictionary of packages (so that the next lookup uses it), it holds the names of all the packages, and only them"

	| packages |
	packages := anOrganizer instVarNamed: #packages.
	(self indexOf: anOrganizer) ifNotNil: [ :index |
		(VMPrimitivePackageOverrides classPool at: #Tally) = packages size ifTrue: [
			| names |
			names := IdentitySet new.
			index do: [ :entry |
				entry isSymbol
					ifTrue: [ names add: entry ]
					ifFalse: [ names addAll: entry ] ].
			self assert: names equals: packages keys asIdentitySet ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> simulate: aBlock andAt: count enteringOf: selector do: anotherBlock [
	"Run aBlock in the simulator, and anotherBlock, at once, as a process of a higher priority would preempt it, when aBlock enters a method of selector for the count-th time; answer whether anotherBlock ran"

	| entered |
	entered := 0.
	^ self
		  simulate: aBlock
		  when: [ :context |
			  context method selector == selector and: [
				  entered := entered + 1.
				  entered = count ] ]
		  do: anotherBlock
]

{ #category : 'helpers' }
VMPrimitiveOverridesPackageTest >> simulate: aBlock when: aConditionBlock do: anotherBlock [
	"Run aBlock in the simulator, and anotherBlock, at once, as a process of a higher priority would preempt it, when aBlock enters a method (a context at its first instruction) for which aConditionBlock answers true; answer whether anotherBlock ran"

	| fired |
	fired := false.
	thisContext
		runSimulated: aBlock
		contextAtEachStep: [ :context |
			(fired not and: [ context pc = context method initialPC and: [ aConditionBlock value: context ] ]) ifTrue: [
				fired := true.
				anotherBlock value ] ].
	^ fired
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testChangesDuringBuild [
	"Another process registers, unregisters or renames a package, or looks up in another organizer, while the index is being built (here before each name of the dictionary is read, and after the last one): the index is dropped or holds the change, and the answers are Pharo's. Without the check of Changes after the build, a package registered there may be missing from the index for good"

	| names changes size |
	names := self namesFrom: self prefixNames , #( 'Zed' 'Renamed' ) random: (Random seed: 1130).
	size := self prefixNames size + 1.
	changes := {
		           [ organizer basicRegisterPackage: (Package named: 'Zed' organizer: organizer) ].
		           [ organizer addPackage: 'Zed' ].
		           [ organizer basicUnregisterPackage: (organizer packageNamed: 'Foo-Bar') ].
		           [ organizer renamePackage: 'Kernel' to: 'Renamed' ].
		           [ (organizer packageNamed: 'Zork') name: 'Zed' ].
		           [ (self organizerWith: #( 'Zed' 'Zed-Tag' )) packageMatchingExtensionName: 'zed-x' ] }.
	self timeLimit: 120 seconds.
	changes do: [ :change |
		1 to: size + 1 do: [ :step |
			organizer := self organizerWith: self prefixNames.
			VMPrimitivePackageOverrides flush.
			self assert: (organizer packageMatchingExtensionName: 'nothing-here') isNil.
			self assert: (self
					 simulate: [ organizer packageMatchingExtensionName: 'nothing-there' ]
					 andAt: step
					 enteringOf: #foldCase:table:
					 do: change).
			self assertSameAnswersFor: names in: organizer.
			self assertIndexComplete: organizer ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testBuildDuringChanges [
	"Another process drops the index and builds it again (two lookups) while PackageOrganizer>>#basicRegisterPackage: or #basicUnregisterPackage: is about to update it, or while the index is not built yet: the index is dropped or holds the change, and the answers are Pharo's. Without the check that the index is the one the method began with, the name may be added to the old index and be missing from the new one"

	| names rebuild |
	names := self namesFrom: self prefixNames , #( 'Zed' ) random: (Random seed: 1131).
	rebuild := [
	           VMPrimitivePackageOverrides flush.
	           organizer packageMatchingExtensionName: 'nothing-here'.
	           organizer packageMatchingExtensionName: 'nothing-there' ].
	#( #( #basicRegisterPackage: #foldCase:table: ) #( #basicUnregisterPackage: #foldCase:table: ) #( #basicRegisterPackage: #includesKey: )
	   #( #basicUnregisterPackage: #includesKey: ) ) do: [ :each |
		| package |
		organizer := self organizerWith: self prefixNames.
		package := each first == #basicRegisterPackage:
			           ifTrue: [ Package named: 'Zed' organizer: organizer ]
			           ifFalse: [ organizer packageNamed: 'Foo-Bar' ].
		VMPrimitivePackageOverrides flush.
		organizer packageMatchingExtensionName: 'nothing-here'.
		"the index is built, unless the change is to be made before it is"
		each last == #foldCase:table: ifTrue: [
			organizer packageMatchingExtensionName: 'nothing-there'.
			self assert: (self indexOf: organizer) notNil ].
		self assert: (self simulate: [ organizer perform: each first with: package ] andAt: 1 enteringOf: each last do: rebuild).
		self assertSameAnswersFor: names in: organizer.
		self assertIndexComplete: organizer ]
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testIndexOfAnotherOrganizer [
	"Lookups in an organizer while the index of another one is built: Pharo's code answers them and the index is kept; they take the index when it is not built, could not be built (a key that is not the name of its package), or was dropped"

	| other index otherNames names |
	names := self namesFrom: #( 'Foo' 'Kernel-Tests' 'Zork' ) random: (Random seed: 3).
	otherNames := self namesFrom: #( 'Qux' 'Qux-Quux' 'Foo' ) random: (Random seed: 4).
	other := self organizerWith: #( 'Qux' 'Qux-Quux' 'Foo' ).
	self assertSameAnswersFor: names in: organizer.
	index := self indexOf: organizer.
	self assert: index notNil.
	"lookups in turn, two in organizer and one in other"
	5 timesRepeat: [
		self assertSameAnswersFor: (names first: 2) in: organizer.
		self assertSameAnswersFor: otherNames in: other.
		self assert: (self indexOf: organizer) == index.
		self assert: (self indexOf: other) isNil ].
	"an index that is not built is not kept"
	VMPrimitivePackageOverrides flush.
	organizer packageMatchingExtensionName: 'nothing-here'.
	self assertSameAnswersFor: otherNames in: other.
	self assert: (self indexOf: other) notNil.
	"an index that could not be built is not kept"
	VMPrimitivePackageOverrides flush.
	(organizer instVarNamed: #packages) at: #NotItsName put: (organizer packageNamed: 'Foo').
	self assertSameAnswersFor: names in: organizer.
	self assert: (VMPrimitivePackageOverrides classPool at: #Index) == false.
	self assertSameAnswersFor: otherNames in: other.
	self assert: (self indexOf: other) notNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testOrganizersOfTheSameSize [
	"Two organizers with as many packages, looked up in turn before the index of the first one is built: the second one takes the index, which is about its dictionary only, and the answers are Pharo's in both"

	| other names otherNames |
	other := self organizerWith: (self prefixNames collect: [ :each | 'Other' , each ]).
	self assert: (other instVarNamed: #packages) size equals: (organizer instVarNamed: #packages) size.
	names := self namesFrom: self prefixNames random: (Random seed: 8).
	otherNames := self namesFrom: (self prefixNames collect: [ :each | 'Other' , each ]) random: (Random seed: 9).
	self assert: (organizer packageMatchingExtensionName: 'nothing-here') isNil.
	self assert: (other packageMatchingExtensionName: 'nothing-there') isNil.
	self assert: (self indexOf: organizer) isNil.
	3 timesRepeat: [
		self assertSameAnswersFor: names in: organizer.
		self assertSameAnswersFor: otherNames in: other.
		self assertIndexComplete: organizer.
		self assertIndexComplete: other ]
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testChangesDuringUpdate [
	"Another process registers a name that differs from others only in its case while PackageOrganizer>>#basicRegisterPackage: or #basicUnregisterPackage: updates the entry of those names: when the method reads the entry (identityIncludes:), or when it writes it (at:put:, removeKey: of the index), where the other process also looks a name up before and after. The index is dropped or holds every name, and the answers are Pharo's, also once the other names are removed. Without the check of Changes in those methods, the name of the other process is lost from the index for good"

	| names |
	names := self namesFrom: #( 'Foo' 'Other' ) random: (Random seed: 1201).
	"the method, the message where the other process runs, the packages, the name registered or unregistered"
	#( #( #package:registeredIn: #identityIncludes: #( 'FOO' 'Foo' 'Other' ) 'foo' ) #( #package:registeredIn: #at:put: #( 'FOO' 'Foo' 'Other' ) 'foo' )
	   #( #package:registeredIn: #at:put: #( 'Foo' 'Other' ) 'foo' ) #( #package:unregisteredFrom: #identityIncludes: #( 'FOO' 'Foo' 'Other' ) 'Foo' )
	   #( #package:unregisteredFrom: #at:put: #( 'FOO' 'Foo' 'Other' ) 'Foo' ) #( #package:unregisteredFrom: #removeKey: #( 'Foo' 'Other' ) 'Foo' ) ) do: [ :case |
		| hook selector index package lookups |
		hook := case first.
		selector := case second.
		organizer := self organizerWith: case third.
		VMPrimitivePackageOverrides flush.
		self assertSameAnswersFor: names in: organizer.
		index := self indexOf: organizer.
		self assert: index notNil.
		package := hook == #package:registeredIn:
			           ifTrue: [ Package named: case last organizer: organizer ]
			           ifFalse: [ organizer packageNamed: case last ].
		lookups := OrderedCollection new.
		self assert: (self
				 simulate: [
					 hook == #package:registeredIn:
						 ifTrue: [ organizer basicRegisterPackage: package ]
						 ifFalse: [ organizer basicUnregisterPackage: package ] ]
				 when: [ :context |
					 context method selector == selector and: [
						 selector == #identityIncludes:
							 ifTrue: [ context sender method == (VMPrimitivePackageOverrides class >> hook) ]
							 ifFalse: [ context receiver == index ] ] ]
				 do: [
					 lookups add: (self answerOf: 'foo-Tests' in: organizer) -> (self pharo: [ self answerOf: 'foo-Tests' in: organizer ]).
					 organizer basicRegisterPackage: (Package named: 'fOO' organizer: organizer).
					 lookups add: (self answerOf: 'foo-Tests' in: organizer) -> (self pharo: [ self answerOf: 'foo-Tests' in: organizer ]) ]).
		lookups do: [ :each | self assert: each key == each value ].
		self assertSameAnswersFor: names in: organizer.
		self assertIndexComplete: organizer.
		"every name of the entry but the one of the other process removed"
		(organizer packages select: [ :each | (each name sameAs: 'foo') and: [ each name ~~ #fOO ] ]) do: [ :each |
			organizer basicUnregisterPackage: each.
			self assertSameAnswersFor: names in: organizer.
			self assertIndexComplete: organizer ].
		self assert: (organizer packageMatchingExtensionName: 'foo-Tests') == (organizer packageNamed: #fOO) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testChangesDuringLookup [
	"Another process drops the index (a package of a name that is not a ByteSymbol added and removed, Package>>#name: of a registered package), or drops it and gives it to another organizer (two lookups there), or registers a package, while a lookup uses the index: when it checks the methods that keep the index (compiledMethodAt:ifAbsent:, sent by hooksAreUnchanged:) and when it reads the index (at:ifAbsent:). The lookup answers Pharo's answer, before or after the change, without an error. Without reading the variables once, the lookup fails (Hooks is nil) or answers from the index of the other organizer"

	| other changes |
	other := self organizerWith: #( 'Foo' 'Zork' ).
	changes := {
		           [ organizer removePackage: (organizer addPackage: 'Zz' , (String with: (Character value: 16r41F))) ].
		           [ (organizer packageNamed: 'Kernel') name: #Kernel ].
		           [
		           (organizer packageNamed: 'Kernel') name: #Kernel.
		           other packageMatchingExtensionName: 'nothing-1'.
		           other packageMatchingExtensionName: 'nothing-2'.
		           other packageMatchingExtensionName: 'nothing-3' ].
		           [ organizer basicRegisterPackage: (Package named: 'foo-bar-x-y' organizer: organizer) ] }.
	changes do: [ :change |
		#( #compiledMethodAt:ifAbsent: #at:ifAbsent: ) do: [ :selector |
			| index before answer after |
			organizer := self organizerWith: self prefixNames.
			VMPrimitivePackageOverrides flush.
			self assertSameAnswersFor: #( 'nothing-here' 'foo-bar-x-y-z' ) in: organizer.
			index := self indexOf: organizer.
			self assert: index notNil.
			before := self pharo: [ organizer packageMatchingExtensionName: 'foo-bar-x-y-z' ].
			self assert: (self
					 simulate: [ answer := self answerOf: 'foo-bar-x-y-z' in: organizer ]
					 when: [ :context |
						 context method selector == selector and: [
							 selector == #at:ifAbsent:
								 ifTrue: [ context receiver == index ]
								 ifFalse: [ context sender method == (VMPrimitivePackageOverrides class >> #hooksAreUnchanged:) ] ] ]
					 do: change).
			after := self pharo: [ organizer packageMatchingExtensionName: 'foo-bar-x-y-z' ].
			self assert: (answer == before or: [ answer == after ]) description: [ 'answer ' , answer printString ].
			self assertSameAnswersFor: #( 'foo-bar-x-y-z' 'kernel-x' 'nothing' ) in: organizer.
			self assertIndexComplete: organizer ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testOrganizersInTurn [
	"Lookups in two organizers in turn while no index is built: the second lookup of the other organizer does not take the index from the first one, which builds it at its next lookup, and the answers are Pharo's. Without that, each lookup made the index about the other organizer, which never built it"

	| other names otherNames |
	other := self organizerWith: #( 'Qux' 'Qux-Quux' ).
	names := #( 'foo-x' 'kernel-tests-y' 'zork' ).
	otherNames := #( 'qux-x' 'qux-quux-y' 'zork' ).
	1 to: 3 do: [ :each |
		self assert: (organizer packageMatchingExtensionName: (names at: each)) == (self pharo: [ organizer packageMatchingExtensionName: (names at: each) ]).
		self assert: (other packageMatchingExtensionName: (otherNames at: each)) == (self pharo: [ other packageMatchingExtensionName: (otherNames at: each) ]) ].
	self assert: (self indexOf: organizer) notNil.
	self assert: (self indexOf: other) isNil.
	"once the organizer of the index is collected, the other one takes it at once"
	organizer := nil.
	Smalltalk garbageCollect.
	self assertSameAnswersFor: otherNames in: other.
	self assert: (self indexOf: other) notNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testSubclassOfPackageOrganizer [
	"In a subclass of PackageOrganizer that hides packages from #packageNames and #packageNamed:ifPresent:, which Pharo's code sends, the answers are those of Pharo's code, and no index is built about its packages"

	| class sub names |
	class := PackageOrganizer newAnonymousSubclass.
	class
		addSelectorSilently: #packageNames
		withMethod: (class compiler source: 'packageNames
	^ super packageNames reject: [ :each | each beginsWith: ''Secret'' ]'; compile).
	class
		addSelectorSilently: #packageNamed:ifPresent:
		withMethod: (class compiler source: 'packageNamed: aSymbol ifPresent: aBlock
	^ (aSymbol beginsWith: ''Secret'') ifFalse: [ super packageNamed: aSymbol ifPresent: aBlock ]'; compile).
	sub := class new.
	sub environment: VMPrimitiveOverridesEnvironment new.
	#( 'Secret' 'Secret-Core' 'Foo' 'Foo-Bar' ) do: [ :each | sub basicRegisterPackage: (Package named: each organizer: sub) ].
	names := self namesFrom: #( 'Secret' 'Secret-Core' 'Foo' 'Foo-Bar' ) random: (Random seed: 1202).
	2 timesRepeat: [ self assertSameAnswersFor: names in: sub ].
	self assert: (sub packageMatchingExtensionName: 'Secret-Core') isNil.
	self assert: (sub packageMatchingExtensionName: 'Foo-Bar-x') == (sub packageNamed: 'Foo-Bar').
	self assert: (self indexOf: sub) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testNoSymbolMade [
	"A ByteString is looked up as a key without being made a Symbol (Symbol class>>#findInterned:): the answers are Pharo's, for names whose Symbol exists and for names whose Symbol does not, and the lookups make no Symbol of those (Pharo's code makes one)"

	| fresh names |
	fresh := (1 to: 20) collect: [ :each | 'VbNoSymbol' , each printString , '-' , Time microsecondClockValue printString , '-Tag' ].
	self assert: (fresh allSatisfy: [ :each | (Symbol findInterned: each) isNil ]).
	names := #( 'Foo' 'Kernel-Tests' 'foo' 'Foo-Bar-x' 'Zork' ) collect: [ :each | each copy ].
	self assert: (names allSatisfy: [ :each | each class == ByteString ]).
	2 timesRepeat: [
		self assertSameAnswersFor: names in: organizer.
		fresh do: [ :each |
			self assert: (organizer packageMatchingExtensionName: each) isNil.
			self assert: (PackageOrganizer default packageMatchingExtensionName: each) isNil ] ].
	self assert: (self indexOf: organizer) notNil.
	self assert: (fresh allSatisfy: [ :each | (Symbol findInterned: each) isNil ]).
	self assert: (organizer packageMatchingExtensionName: 'Kernel-Tests' copy) == (organizer packageNamed: #'Kernel-Tests')
]

{ #category : 'tests' }
VMPrimitiveOverridesPackageTest >> testSmallOrganizers [
	"Organizers of two packages or fewer get no index, and take none from another organizer, also when they are looked up first or in turn with it: Pharo's code answers them (their answers are Pharo's), and the other organizer builds its index"

	| small tiny names |
	small := self organizerWith: #( 'Foo' ).
	tiny := PackageOrganizer new.
	self assert: (small instVarNamed: #packages) size <= 2.
	self assert: (tiny instVarNamed: #packages) size <= 2.
	names := self namesFrom: #( 'Foo' 'Kernel' ) random: (Random seed: 1203).
	3 timesRepeat: [
		self assertSameAnswersFor: names in: small.
		self assertSameAnswersFor: names in: tiny.
		self assert: (self indexOf: small) isNil.
		self assert: (self indexOf: tiny) isNil ].
	self assertSameAnswersFor: names in: organizer.
	self assert: (self indexOf: organizer) notNil.
	self assertSameAnswersFor: names in: small.
	self assert: (self indexOf: organizer) notNil
]
