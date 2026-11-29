"
I check the override of `PackageOrganizer>>#packageMatchingExtensionName:`, which looks names up in an index of the names of the packages (`VMPrimitiveOverrides class>>#packageMatchingExtensionName:in:`), and the overrides that drop the index (`PackageOrganizer>>#basicRegisterPackage:`, `#basicUnregisterPackage:`, `Package>>#name:`). Every answer must be the very package, or nil, or the class of the error, that Pharo's code answers with `VMPrimitiveOverrides hidden: true`, each name asked twice, so that the second answer comes from the index when the first one built it: for the categories of the classes of the image and its extension protocols (with and without their `*`), for names made from the names of the packages (other cases, a `-` and parts after it, a `*` or a `-` before, a character more or less) and for random names; in organizers of my own (`PackageOrganizer new`, whose environment is a `VMPrimitiveOverridesEnvironment`) whose packages have names with common prefixes, names that differ only in their case, an empty name, names with characters of Latin-1; and after each change of their packages: added, removed, renamed, registered and unregistered, a registered package given another name by `Package>>#name:`, a package replaced under its name, and changes of the dictionary of packages that bypass these methods. No plugin is needed.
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
	pool := VMPrimitiveOverrides classPool.
	^ (pool at: #PackageIndexPackages) == (anOrganizer instVarNamed: #packages) ifTrue: [
		  (pool at: #PackageIndex) ifNotNil: [ :index | index == false ifFalse: [ index ] ] ]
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
VMPrimitiveOverridesPackageTest >> prefixNames [

	^ #( 'Foo' 'Foo-Bar' 'Foo-Bar-Baz' 'Foo-Barx' 'FooBar' 'Fo' 'Bar' 'Bar-Foo' 'Kernel' 'Kernel-Tests' 'Kernel-Tests-Extras' 'K' 'K-K' 'A-B-C-D-E' 'A-B' 'A' 'Zork-' 'Zork' )
]

{ #category : 'running' }
VMPrimitiveOverridesPackageTest >> setUp [

	super setUp.
	organizer := self organizerWith: self prefixNames
]

{ #category : 'running' }
VMPrimitiveOverridesPackageTest >> tearDown [

	VMPrimitiveOverrides flushPackageIndex.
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
	self assert: (VMPrimitiveOverrides packageMatchingExtensionName: 'foo' in: (organizer instVarNamed: #packages)) == VMPrimitiveOverrides.
	self assert: (VMPrimitiveOverrides packageMatchingExtensionName: 'qux-quux-x' in: (organizer instVarNamed: #packages)) == VMPrimitiveOverrides.
	self assert: (VMPrimitiveOverrides packageMatchingExtensionName: 'bar-x' in: (organizer instVarNamed: #packages)) == (organizer packageNamed: #Bar).
	self assert: (VMPrimitiveOverrides packageMatchingExtensionName: 'foo-bar-baz-x' in: (organizer instVarNamed: #packages)) == (organizer packageNamed: #'Foo-Bar-Baz')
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
	"The methods that drop the index are the overrides, and the index is built from them; the lookups of the methods of classes keep their checks"

	self assert: VMPrimitiveOverrides packageIndexHooksArePresent.
	self assert: (PackageOrganizer >> #packageMatchingExtensionName:) package name equals: 'VM-Plugins-Primitives-Overrides'.
	self assert: (PackageOrganizer >> #basicRegisterPackage:) package name equals: 'VM-Plugins-Primitives-Overrides'.
	self assert: (PackageOrganizer >> #basicUnregisterPackage:) package name equals: 'VM-Plugins-Primitives-Overrides'.
	self assert: ((Package >> #name:) package name beginsWith: 'VM-Plugins-Primitives-Overrides-Pharo1').
	self assert: (VMPrimitiveOverrides packageIndexHookSelectors allSatisfy: [ :each | (PackageOrganizer includesSelector: each) or: [ Package includesSelector: each ] ]).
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
	"After a change of the packages, Pharo's code answers the first lookup of a name that is not the name of a package, and the second one builds the index; a lookup of the name of a package, or with VMPrimitiveOverrides hidden, does not count"

	organizer addPackage: 'Quux'.
	self assert: (self indexOf: organizer) isNil.
	self assert: (organizer packageMatchingExtensionName: 'Quux') == (organizer packageNamed: 'Quux').
	self pharo: [ organizer packageMatchingExtensionName: 'quux-x' ].
	self assert: (self indexOf: organizer) isNil.
	self assert: (organizer packageMatchingExtensionName: 'quux-x') == (organizer packageNamed: 'Quux').
	self assert: (self indexOf: organizer) isNil.
	self assert: (organizer packageMatchingExtensionName: 'quux-y') == (organizer packageNamed: 'Quux').
	self assert: (self indexOf: organizer) notNil.
	organizer removePackage: 'Quux'.
	self assert: (self indexOf: organizer) isNil.
	self assert: (organizer packageMatchingExtensionName: 'quux-x') isNil.
	self assert: (self indexOf: organizer) isNil.
	self assert: (organizer packageMatchingExtensionName: 'quux-x') isNil.
	self assert: (self indexOf: organizer) notNil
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
	"A method that drops the index, compiled again (here with its own source), drops it: the new method may not"

	#( #basicRegisterPackage: #basicUnregisterPackage: ) do: [ :selector |
		| method |
		self assertSameAnswersFor: #( 'foo-x' 'kernel-tests-x' ) in: organizer.
		self assert: (self indexOf: organizer) notNil.
		method := PackageOrganizer >> selector.
		PackageOrganizer compile: method sourceCode classified: method protocolName.
		self assert: (self indexOf: organizer) isNil ].
	self assertSameAnswersFor: #( 'foo-x' 'kernel-tests-x' ) in: organizer.
	self assert: (self indexOf: organizer) notNil.
	Package compile: (Package >> #name:) sourceCode classified: (Package >> #name:) protocolName.
	self assert: (self indexOf: organizer) isNil.
	self assert: VMPrimitiveOverrides packageIndexHooksArePresent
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
