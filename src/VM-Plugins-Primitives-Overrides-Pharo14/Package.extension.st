Extension { #name : 'Package' }

{ #category : '*VM-Plugins-Primitives-Overrides-Pharo14' }
Package >> name: aSymbol [
	"Set the name of a package. This method is private and should not be used.
	If you wish to rename a package, use #renameTo: instead"
	
	
	"Override of Pharo's method (Kernel-CodeModel, Pharo 14 and later): when I am in the dictionary of packages that the index of the names of packages was built from, the index is dropped first (VMPrimitiveOverrides class>>#packageRenamed:, for PackageOrganizer>>#packageMatchingExtensionName:). Pharo's code below, unchanged"

	VMPrimitiveOverrides packageRenamed: self.
	aSymbol isEmptyOrNil ifTrue: [ self error: 'Cannot have empty or nil package name.' ].
	name := (self sanitizeName: aSymbol) asSymbol
]
