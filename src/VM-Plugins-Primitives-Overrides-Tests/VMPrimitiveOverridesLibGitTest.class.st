"
I check the override of `LGitLibrary>>#initializeStructures` (package `VM-Plugins-Primitives-Overrides-LibGit`, Pharo 13 to 15) and `VMPrimitiveLibGitOverrides`: the layouts of the LGit structures that libgit2 initializes are the sizes of the libgit2 that is loaded, measured in C (the bytes its `git_*_init_options` and `git_remote_init_callbacks` write into a buffer filled with a pattern, as `cSizeOf:` reads them) and, on 64 bits, the size of `git_clone_options` known for its version (408 bytes in 1.4 to 1.8, 416 in 1.9); a layout made stale as an image saved under another libgit2 has it, with another version recorded, is computed again by `initializeStructures`, which records the loaded version; and an unchanged version computes nothing (the compiled specs stay the same objects). In Pharo 12, which has not got the package, and on a VM without libgit2, the tests skip.
"
Class {
	#name : 'VMPrimitiveOverridesLibGitTest',
	#superclass : 'TestCase',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesLibGitTest >> cSizeOf: aSelector [
	"The size of the structure that the function of libgit2 called by aSelector initializes: it copies a whole initial structure (sizeof bytes) into the buffer, so the last byte that differs from the pattern the buffer was filled with is its last one (the larger of two patterns, in case the structure ends with a byte of one)"

	^ (#( 16rA5 16r5A ) collect: [ :pattern |
		   | buffer |
		   buffer := ByteArray new: 4096 withAll: pattern.
		   self assert: (self perform: aSelector with: buffer with: 1) equals: 0.
		   (buffer size to: 1 by: -1)
			   detect: [ :index | (buffer at: index) ~= pattern ]
			   ifNone: [ 0 ] ]) max
]

{ #category : 'libgit2' }
VMPrimitiveOverridesLibGitTest >> checkoutOptionsInit: aByteArray version: anInteger [

	^ self ffiCall: #(int git_checkout_init_options (void *aByteArray, uint anInteger)) library: LGitLibrary
]

{ #category : 'libgit2' }
VMPrimitiveOverridesLibGitTest >> cloneOptionsInit: aByteArray version: anInteger [

	^ self ffiCall: #(int git_clone_init_options (void *aByteArray, uint anInteger)) library: LGitLibrary
]

{ #category : 'libgit2' }
VMPrimitiveOverridesLibGitTest >> fetchOptionsInit: aByteArray version: anInteger [

	^ self ffiCall: #(int git_fetch_init_options (void *aByteArray, uint anInteger)) library: LGitLibrary
]

{ #category : 'helpers' }
VMPrimitiveOverridesLibGitTest >> knownCloneOptionsSizeOf: aVersion [
	"The size of git_clone_options on 64 bits for aVersion of libgit2 ({ major. minor. revision }), where it is known: 408 bytes in 1.4 to 1.8, 416 in 1.9 (git_remote_callbacks gained update_refs); nil elsewhere"

	| major minor |
	Smalltalk vm wordSize = 8 ifFalse: [ ^ nil ].
	major := aVersion first.
	minor := aVersion second.
	major = 1 ifFalse: [ ^ nil ].
	(minor between: 4 and: 8) ifTrue: [ ^ 408 ].
	minor = 9 ifTrue: [ ^ 416 ].
	^ nil
]

{ #category : 'helpers' }
VMPrimitiveOverridesLibGitTest >> library [
	"LGitLibrary's instance, or a skip: in Pharo 12 (no package VM-Plugins-Primitives-Overrides-LibGit) and on a VM without libgit2"

	| library |
	(Smalltalk globals includesKey: #VMPrimitiveLibGitOverrides) ifFalse: [
		^ self skip: 'no VM-Plugins-Primitives-Overrides-LibGit (Pharo 12)' ].
	library := LGitLibrary uniqueInstance.
	library isAvailable ifFalse: [ ^ self skip: 'the VM has no libgit2' ].
	^ library
]

{ #category : 'helpers' }
VMPrimitiveOverridesLibGitTest >> overrides [

	^ Smalltalk globals at: #VMPrimitiveLibGitOverrides
]

{ #category : 'libgit2' }
VMPrimitiveOverridesLibGitTest >> pushOptionsInit: aByteArray version: anInteger [

	^ self ffiCall: #(int git_push_init_options (void *aByteArray, uint anInteger)) library: LGitLibrary
]

{ #category : 'libgit2' }
VMPrimitiveOverridesLibGitTest >> remoteCallbacksInit: aByteArray version: anInteger [

	^ self ffiCall: #(int git_remote_init_callbacks (void *aByteArray, uint anInteger)) library: LGitLibrary
]

{ #category : 'helpers' }
VMPrimitiveOverridesLibGitTest >> structure: aSymbol [

	^ Smalltalk globals at: aSymbol
]

{ #category : 'tests' }
VMPrimitiveOverridesLibGitTest >> testAVersionChangeComputesTheLayoutsAgain [
	"LGitCloneOptions computed with other fetch options than the loaded libgit2's (as an image saved under another libgit2 has it) and another version recorded: initializeStructures computes it again, at the size of the loaded libgit2, and records its version"

	| library cloneOptions fetchOptions other size |
	library := self library.
	cloneOptions := self structure: #LGitCloneOptions.
	fetchOptions := self structure: #LGitFetchOptions.
	size := self cSizeOf: #cloneOptionsInit:version:.
	other := ((Smalltalk globals keys select: [ :each | each beginsWith: 'LGitFetchOptionsV' ]) asSortedCollection
		          collect: [ :each | Smalltalk globals at: each ])
		         detect: [ :each | each byteSize ~= fetchOptions byteSize ]
		         ifNone: [ ^ self skip: 'no other LGitFetchOptions of another size' ].
	[
	Smalltalk globals at: #LGitFetchOptions put: other.
	cloneOptions compileFields.
	self deny: cloneOptions byteSize equals: size.
	self overrides structuresVersion: #( 0 0 0 ).
	library initializeStructures.
	self assert: (Smalltalk globals at: #LGitFetchOptions) identicalTo: fetchOptions.
	self assert: cloneOptions byteSize equals: size.
	self assert: self overrides structuresVersion equals: library version ] ensure: [
		Smalltalk globals at: #LGitFetchOptions put: fetchOptions.
		self overrides structuresVersion: nil.
		library initializeStructures ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLibGitTest >> testAFailureAtTheLoadIsLogged [
	"VMPrimitiveLibGitOverrides class>>#layoutsOf: (what its initialize sends at the load of the package) logs an error of initializeStructures to the log file (Smalltalk logError:inContext:) and answers false, rather than dropping it; it does nothing without libgit2"

	| saved log |
	(Smalltalk globals includesKey: #VMPrimitiveLibGitOverrides) ifFalse: [
		^ self skip: 'no VM-Plugins-Primitives-Overrides-LibGit (Pharo 12)' ].
	saved := Smalltalk logFileName.
	log := FileLocator imageDirectory / ('vmp-libgit-log-' , Time millisecondClockValue printString , '.log').
	[
	Smalltalk logFileName: log basename.
	self deny: (self overrides layoutsOf: (VMPrimitiveOverridesLibGitFailure available: false)).
	self deny: log exists.
	self deny: (self overrides layoutsOf: (VMPrimitiveOverridesLibGitFailure available: true)).
	self assert: log exists.
	self assert: (log contents includesSubstring: 'the layouts of the LGit structures are left to the next start of the image: Error: the layouts failed (VMPrimitiveOverridesLibGitFailure)') ] ensure: [
		Smalltalk logFileName: saved.
		log ensureDelete ]
]

{ #category : 'tests' }
VMPrimitiveOverridesLibGitTest >> testAnImageWithoutAVersionComputesTheLayoutsOnce [
	"No version recorded (an image saved before the package, or loaded on a VM without libgit2): the next initializeStructures computes the layouts, the one after it nothing"

	| library cloneOptions spec |
	library := self library.
	cloneOptions := self structure: #LGitCloneOptions.
	spec := cloneOptions compiledSpec.
	self overrides structuresVersion: nil.
	library initializeStructures.
	self deny: cloneOptions compiledSpec identicalTo: spec.
	self assert: self overrides structuresVersion equals: library version.
	spec := cloneOptions compiledSpec.
	library initializeStructures.
	self assert: cloneOptions compiledSpec identicalTo: spec
]

{ #category : 'tests' }
VMPrimitiveOverridesLibGitTest >> testAnUnchangedVersionComputesNothing [

	| library specs |
	library := self library.
	specs := LGitExternalStructure allSubclasses collect: [ :each | each -> (each instVarNamed: #compiledSpec) ].
	library initializeStructures.
	self deny: (self overrides structuresOf: library).
	specs do: [ :each | self assert: (each key instVarNamed: #compiledSpec) identicalTo: each value ].
	self assert: self overrides structuresVersion equals: library version
]

{ #category : 'tests' }
VMPrimitiveOverridesLibGitTest >> testInitializeStructuresIsTheOverride [

	(Smalltalk globals includesKey: #VMPrimitiveLibGitOverrides) ifFalse: [
		^ self skip: 'no VM-Plugins-Primitives-Overrides-LibGit (Pharo 12)' ].
	self assert: (LGitLibrary >> #initializeStructures) package name equals: 'VM-Plugins-Primitives-Overrides-LibGit'
]

{ #category : 'tests' }
VMPrimitiveOverridesLibGitTest >> testLayoutsAreTheSizesOfTheLoadedLibgit2 [
	"The structures that libgit2 initializes have the sizes of the loaded libgit2, and git_clone_options, on 64 bits, the one known for its version"

	| library known |
	library := self library.
	self assert: self overrides structuresVersion equals: library version.
	{
		(#LGitCloneOptions -> #cloneOptionsInit:version:).
		(#LGitFetchOptions -> #fetchOptionsInit:version:).
		(#LGitPushOptions -> #pushOptionsInit:version:).
		(#LGitRemoteCallbacks -> #remoteCallbacksInit:version:).
		(#LGitCheckoutOptions -> #checkoutOptionsInit:version:) } do: [ :each |
		self assert: (self structure: each key) byteSize equals: (self cSizeOf: each value) ].
	known := self knownCloneOptionsSizeOf: library version.
	known ifNotNil: [ self assert: (self structure: #LGitCloneOptions) byteSize equals: known ]
]
