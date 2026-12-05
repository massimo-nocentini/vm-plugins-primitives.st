Extension { #name : 'LGitLibrary' }

{ #category : '*VM-Plugins-Primitives-Overrides-LibGit' }
LGitLibrary >> initializeStructures [
	"Bind the names of the structures that differ between versions of libgit2 to the classes of the libgit2 that is loaded, then, when that libgit2 is not the one the layouts of the LGit structures were computed for, compute them all again (VMPrimitiveLibGitOverrides class>>#structuresOf:).

	Override of Pharo's method (LibGit-Core, Pharo 13 to 15), which initializeLibGit2 sends at every start of the image. Pharo's code is the four bindings below (and in Pharo 13 a reset of the methods of the FFI when the version changes, which structuresOf: keeps): it leaves the layouts of the structures that embed these by value (LGitCloneOptions embeds LGitFetchOptions, the fetch and push options embed LGitRemoteCallbacks) as the session that computed them left them. An image whose LGitCloneOptions was computed under libgit2 1.4 to 1.8 (408 bytes) that starts under libgit2 1.9 allocates 408 bytes for the options, into which git_clone_options_init writes 416: the 8 bytes past them are the size of the next chunk of the C heap, and a later free() aborts the VM"

	Smalltalk environment
		at: #LGitBlameHunk put: self blameHunkStructureClass;
		at: #LGitFetchOptions put: self fetchOptionsStructureClass;
		at: #LGitPushOptions put: self pushOptionsStructureClass;
		at: #LGitRemoteCallbacks put: self remoteCallbacksStructureClass.
	VMPrimitiveLibGitOverrides structuresOf: self
]
