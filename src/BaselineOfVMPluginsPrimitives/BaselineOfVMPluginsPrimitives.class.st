"
I load the Smalltalk side of the UtilsPlugin of the Pharo VM (pharo-vm, `plugins/UtilsPlugin`, `docs/UtilsPlugin.md`):

- `VM-Plugins-Primitives` (group `Core`): the fused multiply-add of Floats (`Float>>#times:plus:`), the splitting of strings (`String>>#strtok:inclusive:`, `String>>#linesIncludeEmptySubstrings:`), the points of Bezier curves by the de Casteljau scheme (`SequenceableCollection>>#bezierPointsAt:`), Knuth's lagged Fibonacci generator (`KnuthRandom`) and Vigna's SplitMix64 (`SplitMix64`). Each answers through the plugin when the VM has it, and through its Smalltalk twin (`UtilsPluginSmalltalk`) otherwise, with the same result, bit for bit;
- `VM-Plugins-Primitives-Tests` (group `Tests`): their tests, on both ways;
- `VM-Plugins-Primitives-Cairo` (group `Cairo`, opt-in, not in `default`): the image side of the CairoPlugin (pharo-vm, `plugins/CairoPlugin`, `docs/CairoPlugin.md`), Athens drawing through cairo without the FFI's callout: `CairoPlugin install` patches the hot Athens-Cairo methods at run time (reversibly, `CairoPlugin uninstall`), each falling back to its original FFI callout when the primitive fails or the VM has no plugin;
- `VM-Plugins-Primitives-Cairo-Tests` (group `CairoTests`) and `VM-Plugins-Primitives-Cairo-Benchmarks` (group `CairoBenchmarks`): its tests and benchmarks;
- `VM-Plugins-Primitives-Overrides` (group `Overrides`, opt-in, not in `default`): overrides of methods of Pharo (sorting, Zinc's base64, MD5, integer printing, the ZipPlugin's methods, MatrixTransform2x3, SHA-256, the gcd of LargeIntegers, canUnderstand: and allImplementorsOf:, the preambles of the sources and, without a primitive of a plugin, the regex matcher) that try primitives of the VM first, or read from the buffer they have, and run Pharo's code otherwise, with the same answers; it requires `VM-Plugins-Primitives-Overrides-Support` (`VMPrimitiveOverrides` and the new methods the overrides send), loaded first, so that each override works as soon as it is compiled (the compiler itself prints integers and sorts);
- `VM-Plugins-Primitives-Overrides-Pharo12` (Pharo 12 and 13) and `VM-Plugins-Primitives-Overrides-Pharo14` (Pharo 14 and later) (group `Overrides` too, the one of the image's version): the overrides whose Pharo code differs between them: the loop of `ChunkReadStream`, `#basicNextChunk` in Pharo 12 and 13, `#next` in Pharo 14 and later, and `readStreamAtFileIndex:atPosition:ifPresent:ifAbsent:` (behind `sourceCode` and `timeStamp`) of `SourceFileArray` in Pharo 12 and 13, of `FilesSourcesManager` in Pharo 14 and later; `VM-Plugins-Primitives-Overrides-Pharo15` (Pharo 15 and 16, group `Overrides` too): `SystemNavigation>>#allReferencesTo:`, whose code in Pharo 15 asks for the index of the special selector once per behavior;
- `VM-Plugins-Primitives-Overrides-SpecialSelectors` (group `Overrides` too): `SmalltalkImage>>#specialSelectorIndexOrNil:`, behind every search of senders and references, without a primitive of a plugin. It is a package of its own, as the dates below, so that loading an older version of this baseline, which has not got it, leaves it in place: the older `VM-Plugins-Primitives-Overrides` would remove it without giving Pharo's method back, and the searches would fail;
- `VM-Plugins-Primitives-Overrides-Dates-Support` and `VM-Plugins-Primitives-Overrides-Dates` (group `Overrides` too): `VMPrimitiveDateOverrides` and the methods the overrides of dates send, then the overrides of `DateAndTime>>#+` and `#dayMonthYearDo:`; `VM-Plugins-Primitives-Overrides-Dates-Pharo12` (Pharo 12) and `-Dates-Pharo13` (13 and later): `Date>>#addMonths:`; `-Dates-Pharo12to13` (Pharo 12 and 13) and `-Dates-Pharo14` (14 and later): `Timespan>>#-`, `Date>>#addDays:` and, in Pharo 12 and 13, `DateAndTime>>#-`. They are packages of their own so that loading an older version of this baseline, which has none of them, leaves them as they are;
- `VM-Plugins-Primitives-Overrides-StringHash` (group `Overrides` too): the override of `String class>>#stringHash:initialHash:` (the hash of ByteStrings and ByteSymbols that `MCMethodDefinition>>#hash`, `Path>>#hash` and Metacello's registrations send to `String`), whose fast path is Pharo's `ByteString class>>#stringHash:initialHash:` (the primitive `primitiveStringHash` of the `MiscPrimitivePlugin`), and Pharo's code of it in `WideString class` and `WideSymbol class`. It requires no other package and reads no variable: Monticello hashes its definitions through that method while it loads, so it works as soon as it is compiled, in any load, and loading an older version of this baseline, which does not name it, leaves it as it is;
- `VM-Plugins-Primitives-Overrides-Strings-Support` and `VM-Plugins-Primitives-Overrides-Strings` (group `Overrides` too): `VMPrimitiveStringOverrides` and the methods it sends, then the override of `String>>#substrings:` (also behind `substrings`), packages of their own for the same reason;
- `VM-Plugins-Primitives-Overrides-Packages-Support` and `VM-Plugins-Primitives-Overrides-Packages` (group `Overrides` too): `VMPrimitivePackageOverrides` and the methods that the overrides of the lookup of packages send, then `PackageOrganizer>>#packageMatchingExtensionName:`, `#basicRegisterPackage:` and `#basicUnregisterPackage:`; `-Packages-Pharo12` (Pharo 12 and 13) and `-Packages-Pharo14` (14 and later): `Package>>#name:`. Packages of their own too, for the same reason;
- `VM-Plugins-Primitives-Overrides-Text-Support` and `VM-Plugins-Primitives-Overrides-Text` (group `Overrides` too): `VMPrimitiveTextOverrides` (the switch) and the methods that the override of `RunArray>>#copyReplaceFrom:to:with:` sends, then that override (behind the appends, replacements, concatenations and attributes of Texts), without a primitive; packages of their own for the same reason;
- `VM-Plugins-Primitives-Overrides-Collections-Support` and `VM-Plugins-Primitives-Overrides-Collections` (group `Overrides` too): `VMPrimitiveCollectionOverrides` (the switch) and the methods that the overrides of the enumerations of hashed collections send, then those overrides: `Dictionary>>#collect:`, `#select:` (behind `reject:`), `#associationsSelect:`, `#select:thenCollect:` and `#reject:thenCollect:`, and `Set>>#select:`, `#select:thenCollect:`, `#reject:thenCollect:`, `Bag>>#select:` and `#collect:` (`select:` also behind `reject:`; Set and Bag inherit them from `Collection`), whose answers are made once, of their final size (those of the enumerations that collect values into a Set or a Bag grow as Pharo's, sooner when they cluster, and end as large as Pharo's), where Pharo's code adds to a table that grows and takes a time quadratic in the size for some capacities (31 s for `collect:` over 1,000,000 SmallIntegers); without a primitive; packages of their own for the same reason, loaded with doits (`collectionsSupportPreLoad`, `collectionsSupportPostLoad`, `collectionsOverridesPreLoad`, `collectionsOverridesPostLoad`: the switch, the global variable `VMPrimitiveCollectionOverridesActive`, is `#loading`, Pharo's code, from before the first package until both are loaded; a load without the baseline must define it first, `Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: nil`, see `VMPrimitiveCollectionOverrides`);
- `VM-Plugins-Primitives-Overrides-LibGit` (Pharo 13 to 15, group `Overrides` too): the override of `LGitLibrary>>#initializeStructures` and `VMPrimitiveLibGitOverrides`, which compute the layouts of the LGit structures again when the image starts under another libgit2 than the one they were computed for (an image whose layouts are those of libgit2 1.4 to 1.8 aborts in its first https clone under 1.9). It requires no other package; Pharo 12, which binds libgit2 another way, does not load it;
- `VM-Plugins-Primitives-Overrides-Tests` (group `OverridesTests`): their tests, which compare both ways.
- `VM-Plugins-Services` (group `Services`, opt-in, not in `default`): what the Smalltalk sides of several plugins share about the VM: `VMServices class>>#mayWait` (false on WebAssembly while an FFI callback runs, natively always true) and the error `VMWaitInCallback`;
- `AsyncJobs` (group `Async`, opt-in, not in `default`; it requires `VM-Plugins-Services`): the image's half of the asynchronous jobs of the VM core (pharo-vm, `plugins/AsyncJobsPlugin`, `docs/AsyncJobs.md`): `AsyncJobs` (the pool, its dispatcher, the sessions), `AsyncJob`, `AsyncJobsPrimitives` and the errors `AsyncJobError`, `AsyncJobFailed`, `AsyncJobCancelled`, `AsyncJobStale`, `AsyncJobsLimit`, `AsyncJobsUnavailable`; the plugins with jobs of their own (the ZstdPlugin) build on it;
- `AsyncJobs-Tests` (group `AsyncTests`): its tests, on the probe jobs of the `AsyncJobsPlugin`, which skip when the VM has not got it (but those of the unavailable case).
- `CallbackKit` (group `Callbacks`, opt-in, not in `default`): the image's half of the callback kit (pharo-vm, `plugins/CallbackKit`, `docs/CallbackKit.md`), with which a plugin's library calls back into the image in the middle of a primitive (SQL functions and collations, regex callouts): `CallbackKitOperation` (runs a callback-capable primitive, evaluating each request's block in the calling process), `CallbackKitRegistry` (the blocks), `CallbackKit` (backends, sessions) and the errors `CallbackKitError`, `CallbackKitAborted`, `CallbackKitStale`, `CallbackKitTooDeep`, `CallbackKitBadAnswer`, `CallbackKitWrongThread`, `CallbackKitUnavailable`; the `Callbacks` group of sqlite.st builds on it;
- `CallbackKit-Tests` (group `CallbacksTests`): its tests, on the `CallbackKitTestPlugin` of the VM, which skip when the plugin has no backend (WebAssembly) or the VM has not got it (but those of the unavailable case);
- `CallbackKit-Benchmarks` (group `CallbacksBenchmarks`, opt-in; it requires `CallbackKit-Tests`): `CallbackKitBenchmark`, the cost of a callback of the kit (M1 of gate G-C) and of an operation, on the `CallbackKitTestPlugin`.

```smalltalk
Metacello new
	baseline: 'VMPluginsPrimitives';
	repository:
	'github://massimo-nocentini/vm-plugins-primitives.st:master/src';
	load
```

and, for the Cairo packages, `load: #( 'Cairo' )` (or `#( 'Cairo' 'CairoTests' )`); for the overrides, `load: #( 'Overrides' )`; for the asynchronous jobs, `load: #( 'Async' )` (or `#( 'Async' 'AsyncTests' )`; a group cannot have the name of a package, so the group of the package `AsyncJobs` is `Async`); for the callback kit, `load: #( 'Callbacks' )` (or `#( 'Callbacks' 'CallbacksTests' )`, the group of the package `CallbackKit` being `Callbacks` for the same reason; `CallbacksBenchmarks` for `CallbackKitBenchmark`).
"
Class {
	#name : 'BaselineOfVMPluginsPrimitives',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfVMPluginsPrimitives',
	#package : 'BaselineOfVMPluginsPrimitives'
}

{ #category : 'baselines' }
BaselineOfVMPluginsPrimitives >> baseline: spec [

	<baseline>
	spec for: #common do: [
		spec
			package: 'VM-Plugins-Primitives';
			package: 'VM-Plugins-Primitives-Tests'
			with: [ spec requires: #( 'VM-Plugins-Primitives' ) ].
		spec
			package: 'VM-Plugins-Primitives-Cairo'
			with: [ spec postLoadDoIt: #cairoPluginPostLoad ];
			package: 'VM-Plugins-Primitives-Cairo-Tests'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Cairo' ) ];
			package: 'VM-Plugins-Primitives-Cairo-Benchmarks'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Cairo-Tests' ) ].
		spec
			package: 'VM-Plugins-Primitives-Overrides-Support';
			package: 'VM-Plugins-Primitives-Overrides'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Support' ) ];
			package: 'VM-Plugins-Primitives-Overrides-Dates-Support'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Support' ) ];
			package: 'VM-Plugins-Primitives-Overrides-Dates'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Dates-Support' ) ];
			package: 'VM-Plugins-Primitives-Overrides-SpecialSelectors'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Support' ) ];
			package: 'VM-Plugins-Primitives-Overrides-StringHash';
			package: 'VM-Plugins-Primitives-Overrides-Strings-Support'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Support' ) ];
			package: 'VM-Plugins-Primitives-Overrides-Strings'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Strings-Support' ) ];
			package: 'VM-Plugins-Primitives-Overrides-Packages-Support'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Support' ) ];
			package: 'VM-Plugins-Primitives-Overrides-Packages'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Packages-Support' ) ];
			package: 'VM-Plugins-Primitives-Overrides-Text-Support'
			with: [
				spec
					requires: #( 'VM-Plugins-Primitives-Overrides-Support' );
					preLoadDoIt: #textSupportPreLoad;
					postLoadDoIt: #textSupportPostLoad ];
			package: 'VM-Plugins-Primitives-Overrides-Text'
			with: [
				spec
					requires: #( 'VM-Plugins-Primitives-Overrides-Text-Support' );
					preLoadDoIt: #textOverridesPreLoad ];
			package: 'VM-Plugins-Primitives-Overrides-Collections-Support'
			with: [
				spec
					requires: #( 'VM-Plugins-Primitives-Overrides-Support' );
					preLoadDoIt: #collectionsSupportPreLoad;
					postLoadDoIt: #collectionsSupportPostLoad ];
			package: 'VM-Plugins-Primitives-Overrides-Collections'
			with: [
				spec
					requires: #( 'VM-Plugins-Primitives-Overrides-Collections-Support' );
					preLoadDoIt: #collectionsOverridesPreLoad;
					postLoadDoIt: #collectionsOverridesPostLoad ];
			package: 'VM-Plugins-Primitives-Overrides-Tests'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides' 'VM-Plugins-Primitives-Overrides-Dates' 'VM-Plugins-Primitives-Overrides-SpecialSelectors' 'VM-Plugins-Primitives-Overrides-StringHash' 'VM-Plugins-Primitives-Overrides-Strings' 'VM-Plugins-Primitives-Overrides-Packages' 'VM-Plugins-Primitives-Overrides-Text' 'VM-Plugins-Primitives-Overrides-Collections' ) ].
		spec
			package: 'VM-Plugins-Services';
			package: 'AsyncJobs' with: [ spec requires: #( 'VM-Plugins-Services' ) ];
			package: 'AsyncJobs-Tests' with: [ spec requires: #( 'AsyncJobs' ) ].
		spec
			package: 'CallbackKit';
			package: 'CallbackKit-Tests' with: [ spec requires: #( 'CallbackKit' ) ];
			package: 'CallbackKit-Benchmarks' with: [ spec requires: #( 'CallbackKit-Tests' ) ].
		spec
			group: 'Core' with: #( 'VM-Plugins-Primitives' );
			group: 'Tests' with: #( 'VM-Plugins-Primitives-Tests' );
			group: 'Cairo' with: #( 'VM-Plugins-Primitives-Cairo' );
			group: 'CairoTests' with: #( 'VM-Plugins-Primitives-Cairo-Tests' );
			group: 'CairoBenchmarks' with: #( 'VM-Plugins-Primitives-Cairo-Benchmarks' );
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides' 'VM-Plugins-Primitives-Overrides-Dates' 'VM-Plugins-Primitives-Overrides-SpecialSelectors' 'VM-Plugins-Primitives-Overrides-StringHash' 'VM-Plugins-Primitives-Overrides-Strings' 'VM-Plugins-Primitives-Overrides-Packages' 'VM-Plugins-Primitives-Overrides-Text' 'VM-Plugins-Primitives-Overrides-Collections' );
			group: 'OverridesTests' with: #( 'VM-Plugins-Primitives-Overrides-Tests' );
			group: 'Services' with: #( 'VM-Plugins-Services' );
			group: 'Async' with: #( 'AsyncJobs' );
			group: 'AsyncTests' with: #( 'AsyncJobs-Tests' );
			group: 'Callbacks' with: #( 'CallbackKit' );
			group: 'CallbacksTests' with: #( 'CallbackKit-Tests' );
			group: 'CallbacksBenchmarks' with: #( 'CallbackKit-Benchmarks' );
			group: 'default' with: #( 'Core' 'Tests' ).
		spec postLoadDoIt: #overridesPostLoad ].
	"ChunkReadStream's loop is #basicNextChunk in Pharo 12 and 13, #next in Pharo 14 and later; the sources are read by SourceFileArray in Pharo 12 and 13, by FilesSourcesManager in Pharo 14 and later"
	spec for: #( #'pharo12.x' #'pharo13.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Pharo12'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Support' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Pharo12' ) ].
	spec for: #( #'pharo14.x' #'pharo15.x' #'pharo16.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Pharo14'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Support' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Pharo14' ) ].
	"SystemNavigation>>#allReferencesTo: sends specialSelectorIndexOrNil: once per query in Pharo 12 to 14, once per behavior in Pharo 15 and later"
	spec for: #( #'pharo15.x' #'pharo16.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Pharo15'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Support' 'VM-Plugins-Primitives-Overrides-SpecialSelectors' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Pharo15' ) ].
	"The layouts of the LGit structures, computed again by LGitLibrary>>#initializeStructures when the image starts under another libgit2: Pharo 13 to 15 (Pharo 12 has no initializeStructures)"
	spec for: #( #'pharo13.x' #'pharo14.x' #'pharo15.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-LibGit';
			package: 'VM-Plugins-Primitives-Overrides-Tests'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-LibGit' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-LibGit' ) ].
	"The arithmetic of dates: Date>>#addMonths: is one code in Pharo 12, another in 13 and later; the subtractions of Timespan and DateAndTime and Date>>#addDays: one in Pharo 12 and 13, another in 14 and later"
	spec for: #'pharo12.x' do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Dates-Pharo12'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Dates-Support' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Dates-Pharo12' ) ].
	spec for: #( #'pharo13.x' #'pharo14.x' #'pharo15.x' #'pharo16.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Dates-Pharo13'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Dates-Support' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Dates-Pharo13' ) ].
	spec for: #( #'pharo12.x' #'pharo13.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Dates-Pharo12to13'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Dates-Support' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Dates-Pharo12to13' ) ].
	spec for: #( #'pharo14.x' #'pharo15.x' #'pharo16.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Dates-Pharo14'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Dates-Support' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Dates-Pharo14' ) ].
	"Package>>#name: sanitizes the name in Pharo 14 and later"
	spec for: #( #'pharo12.x' #'pharo13.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Packages-Pharo12'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Packages-Support' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Packages-Pharo12' ) ].
	spec for: #( #'pharo14.x' #'pharo15.x' #'pharo16.x' ) do: [
		spec
			package: 'VM-Plugins-Primitives-Overrides-Packages-Pharo14'
			with: [ spec requires: #( 'VM-Plugins-Primitives-Overrides-Packages-Support' ) ];
			group: 'Overrides' with: #( 'VM-Plugins-Primitives-Overrides-Packages-Pharo14' ) ]
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> cairoPluginPostLoad [
	"After a load of VM-Plugins-Primitives-Cairo: a newer version loaded over an image with the patches of an older one replaces them (CairoPlugin class>>refreshAfterLoad; its class initialize runs again only when its own source changes)"

	(Smalltalk globals at: #CairoPlugin ifAbsent: [ nil ]) ifNotNil: [ :c |
		c refreshAfterLoad ]
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> collectionsOverridesPostLoad [
	"After VM-Plugins-Primitives-Overrides-Collections is loaded: the switch of the overrides from VMPrimitiveOverrides hidden (VMPrimitiveCollectionOverrides class>>#loaded), now that the overrides and the methods they send are all installed"

	(Smalltalk globals at: #VMPrimitiveCollectionOverrides ifAbsent: [ nil ]) ifNotNil: [ :class |
		(class class canUnderstand: #loaded)
			ifTrue: [ class loaded ]
			ifFalse: [ class hidden: (Smalltalk globals at: #VMPrimitiveOverrides) hidden ] ]
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> collectionsOverridesPreLoad [
	"Before VM-Plugins-Primitives-Overrides-Collections is loaded: its overrides read the global variable VMPrimitiveCollectionOverridesActive, which must exist when they are compiled (an undeclared one would raise UndeclaredVariableRead in the enumerations of every Dictionary of 4 keys or more until the load ends), and Monticello installs them one by one: it is set to #loading (VMPrimitiveCollectionOverrides class>>#loading), so that they run Pharo's code until collectionsOverridesPostLoad"

	Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: #loading
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> collectionsSupportPostLoad [
	"After VM-Plugins-Primitives-Overrides-Collections-Support is loaded: nothing while the switch is #loading (collectionsSupportPreLoad), which collectionsOverridesPostLoad, or overridesPostLoad when the overrides were not loaded again, ends; otherwise the switch from VMPrimitiveOverrides hidden"

	(Smalltalk globals at: #VMPrimitiveCollectionOverrides ifAbsent: [ nil ]) ifNotNil: [ :class |
		class active == #loading ifFalse: [ class hidden: (Smalltalk globals at: #VMPrimitiveOverrides) hidden ] ]
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> collectionsSupportPreLoad [
	"Before VM-Plugins-Primitives-Overrides-Collections-Support is loaded, over a version of it or for the first time: Monticello installs its methods one by one, and a new helper may send a method of the package that is not installed yet. The switch of the overrides, the global variable VMPrimitiveCollectionOverridesActive, is set (defined, the first time) to #loading, so that they run Pharo's code until the overrides are loaded too (collectionsOverridesPostLoad, or overridesPostLoad when they are unchanged): VMPrimitiveCollectionOverrides class>>#initialize and collectionsSupportPostLoad leave it alone"

	Smalltalk globals at: #VMPrimitiveCollectionOverridesActive put: #loading
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> textSupportPostLoad [
	"After VM-Plugins-Primitives-Overrides-Text-Support is loaded: the switch of the override of RunArray>>#copyReplaceFrom:to:with: back to what VMPrimitiveOverrides hidden gives (textSupportPreLoad set it to SmallInteger maxVal; VMPrimitiveTextOverrides class>>#initialize runs only when its package is first loaded or its source changes)"

	(Smalltalk globals at: #VMPrimitiveTextOverrides ifAbsent: [ nil ]) ifNotNil: [ :class |
		class hidden: (Smalltalk globals at: #VMPrimitiveOverrides) hidden ]
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> textSupportPreLoad [
	"Before VM-Plugins-Primitives-Overrides-Text-Support is loaded over a version of it: Monticello installs its methods one by one, and a new copyReplaceRunsFrom:to:with: may send a method of the package that is not installed yet. The switch of the override, when it exists, is set to SmallInteger maxVal, so that the override runs Pharo's code until textSupportPostLoad"

	(Smalltalk globals includesKey: #VMPrimitiveTextOverridesRuns) ifTrue: [
		Smalltalk globals at: #VMPrimitiveTextOverridesRuns put: SmallInteger maxVal ]
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> textOverridesPreLoad [
	"Before VM-Plugins-Primitives-Overrides-Text is loaded: the override of RunArray>>#copyReplaceFrom:to:with: compares runs size with the global variable VMPrimitiveTextOverridesRuns, which must then be a SmallInteger (VMPrimitiveTextOverrides class>>#initialize sets it when its package is first loaded; an earlier version left it nil while hidden)"

	(Smalltalk globals at: #VMPrimitiveTextOverridesRuns ifAbsent: [ nil ]) class == SmallInteger ifFalse: [
		Smalltalk globals at: #VMPrimitiveTextOverridesRuns put: ((Smalltalk globals at: #VMPrimitiveTextOverrides ifAbsent: [ nil ])
				 ifNil: [ SmallInteger maxVal ]
				 ifNotNil: [ :class |
					 class hidden: (Smalltalk globals at: #VMPrimitiveOverrides) hidden.
					 class runsMinimum ]) ]
]

{ #category : 'doits' }
BaselineOfVMPluginsPrimitives >> overridesPostLoad [
	"After a load: an image that had loaded an earlier version of the overrides, with the package VM-Plugins-Primitives-Overrides-Pharo13 (Pharo 13 and later; now VM-Plugins-Primitives-Overrides-Pharo12 covers Pharo 12 and 13, VM-Plugins-Primitives-Overrides-Pharo14 Pharo 14 and later), gets Pharo's ChunkReadStream>>#next back in Pharo 13, and loses that package once it is empty (VMPrimitiveOverrides class>>#forgetPharo13Package); the switch of the overrides of the enumerations of hashed collections, #loading when VM-Plugins-Primitives-Overrides-Collections-Support was loaded and the overrides not (unchanged), is set (VMPrimitiveCollectionOverrides class>>#loaded)"

	(Smalltalk globals at: #VMPrimitiveOverrides ifAbsent: [ nil ]) ifNotNil: [ :c |
		(c class canUnderstand: #forgetPharo13Package) ifTrue: [ c forgetPharo13Package ] ].
	(Smalltalk globals at: #VMPrimitiveCollectionOverrides ifAbsent: [ nil ]) ifNotNil: [ :class |
		(class class canUnderstand: #loaded) ifTrue: [ class loaded ] ]
]
