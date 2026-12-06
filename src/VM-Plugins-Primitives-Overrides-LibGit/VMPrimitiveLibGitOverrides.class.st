"
I keep the layouts of the structures of libgit2 (`LGitExternalStructure` and its subclasses, Iceberg's `LibGit-Core`) those of the libgit2 that the image runs on, for the override of `LGitLibrary>>#initializeStructures` of my package, which Pharo sends at every start of the image (`LGitLibrary class>>#startUp:`, then `initializeLibGit2`, when the VM has libgit2).

Pharo's method binds the names of the structures that differ between versions of libgit2 (`LGitFetchOptions`, `LGitPushOptions`, `LGitRemoteCallbacks`, `LGitBlameHunk`) to the classes of the loaded one, but leaves the layouts of the structures that embed them by value as the session that computed them left them. An image whose `LGitCloneOptions` was computed under libgit2 1.4 to 1.8 (408 bytes, `fetch_opts` at 208) and that starts under libgit2 1.9 (`git_clone_options` of 416 bytes, `fetch_opts` 216 bytes long) allocates 408 bytes for the options of a clone, into which `git_clone_options_init` writes 416: the 8 bytes past them are the size of the next chunk of the C heap, and a later `free()` aborts the VM (on Linux in libcrypto, while it reads the system's CA bundle for the first https clone). The batteries and Bloc images of pharo-vm are built on a VM whose libgit2 is 1.4, and run on its VMs, whose libgit2 is 1.9.

`structuresOf:` compares the version of the loaded libgit2 with the one the layouts were computed for, my class variable `StructuresVersion` (nil in an image that has not started with my package yet, which then computes them once), and when they differ computes the layout of every LGit structure again (`LGitExternalStructure resetAllStructures`, the nested structures first; about 14 ms on Cog), then remembers the version. An unchanged version computes nothing. Pharo 13's `initializeStructures` also resets the methods of the FFI (`FFIMethodRegistry resetAll`) when the version differs from its class variable `LastLibgitVersion`: in Pharo 13, `structuresOf:` does that too, with that variable.

My `initialize`, at the load of my package, sends `initializeStructures` at once when the VM has libgit2 (`layoutsOf:`): an image that runs under another libgit2 than the one its layouts were computed for is right without a restart. An error there leaves the layouts to the next start and is logged (`Smalltalk logError:inContext:`: the standard error and PharoDebug.log), not dropped. Pharo 12 binds libgit2 another way (it has no `initializeStructures` and no `LGitCloneOptions`): my package is loaded in Pharo 13 to 15 only.

Unloading my package removes `LGitLibrary>>#initializeStructures` (Monticello does not put back the method an extension replaced): `initializeLibGit2` then fails at every start, and Iceberg has no libgit2. See the README.
"
Class {
	#name : 'VMPrimitiveLibGitOverrides',
	#superclass : 'Object',
	#classVars : [
		'StructuresVersion'
	],
	#category : 'VM-Plugins-Primitives-Overrides-LibGit',
	#package : 'VM-Plugins-Primitives-Overrides-LibGit'
}

{ #category : 'class initialization' }
VMPrimitiveLibGitOverrides class >> initialize [
	"At the load of my package: the layouts of the libgit2 that is loaded, when the VM has one (on a VM without libgit2 nothing, and the first start on a VM with it computes them); layoutsOf: logs an error and leaves them to the next start"

	(Smalltalk globals at: #LGitLibrary ifAbsent: [ nil ]) ifNotNil: [ :class | self layoutsOf: class uniqueInstance ]
]

{ #category : 'layouts' }
VMPrimitiveLibGitOverrides class >> layoutsOf: aLGitLibrary [
	"Send aLGitLibrary initializeStructures when the VM has its libgit2 (initialize, at the load of my package): true when it ran, false without libgit2 or when it failed. An error leaves the layouts to the next start of the image, which sends initializeStructures again (LGitLibrary class>>#startUp:, initializeLibGit2), and is logged, not dropped: Smalltalk logError:inContext: writes it with its stack to the standard error and to the log file (PharoDebug.log, Smalltalk logFileName); the load goes on"

	aLGitLibrary isAvailable ifFalse: [ ^ false ].
	^ [
	  aLGitLibrary initializeStructures.
	  true ]
		  on: Error
		  do: [ :error |
			  Smalltalk
				  logError: 'VMPrimitiveLibGitOverrides: the layouts of the LGit structures are left to the next start of the image: ' , error description
				  inContext: error signalerContext.
			  error return: false ]
]

{ #category : 'layouts' }
VMPrimitiveLibGitOverrides class >> resetFFIMethodsOf: aLGitLibrary version: anArray [
	"Pharo 13's initializeStructures, whose class has the class variable LastLibgitVersion, also resets the methods of the FFI when the version of libgit2, anArray, differs from that variable, and sets it (Pharo 14 and 15 have neither): the same here, with that variable"

	| libraryClass |
	libraryClass := aLGitLibrary class.
	(libraryClass classVarNames includes: #LastLibgitVersion) ifFalse: [ ^ self ].
	(libraryClass classVarNamed: #LastLibgitVersion) = anArray ifTrue: [ ^ self ].
	libraryClass classVarNamed: #LastLibgitVersion put: anArray.
	FFIMethodRegistry resetAll
]

{ #category : 'layouts' }
VMPrimitiveLibGitOverrides class >> structuresOf: aLGitLibrary [
	"Sent by LGitLibrary>>#initializeStructures once it has bound the names of the structures that differ between versions: when the libgit2 of aLGitLibrary is not the one the layouts of the LGit structures were computed for, compute them all again (the nested ones first), for this libgit2, and remember its version. Answer whether they were computed"

	| version |
	version := aLGitLibrary version.
	self resetFFIMethodsOf: aLGitLibrary version: version.
	StructuresVersion = version ifTrue: [ ^ false ].
	LGitExternalStructure resetAllStructures.
	StructuresVersion := version.
	^ true
]

{ #category : 'accessing' }
VMPrimitiveLibGitOverrides class >> structuresVersion [
	"The version of the libgit2 the layouts of the LGit structures were computed for, as LGitLibrary>>#version answers it ({ major. minor. revision }), or nil before the first start of the image with my package"

	^ StructuresVersion
]

{ #category : 'accessing' }
VMPrimitiveLibGitOverrides class >> structuresVersion: anArrayOrNil [
	"For the tests: the version the layouts are taken to be computed for (nil or another version: the next initializeStructures computes them)"

	StructuresVersion := anArrayOrNil
]
