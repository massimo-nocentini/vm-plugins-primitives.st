Extension { #name : 'Package' }

{ #category : '*VM-Plugins-Primitives-Overrides-Packages-Pharo14' }
Package >> name: aSymbol [
	"Set the name of a package. This method is private and should not be used.
	If you wish to rename a package, use #renameTo: instead"
	
	
	"Override of Pharo's method (Kernel-CodeModel, Pharo 14 and later): when I am registered under my name in the dictionary of packages that the index of the names of PackageOrganizer>>#packageMatchingExtensionName: is about, that index is dropped first (VMPrimitivePackageOverrides class>>#packageRenamed:); nothing is sent when I have no name yet (a new package, which no dictionary holds under its name; this is tested first, since it is the case of every new package), nor when the switch VMPrimitivePackageOverridesActive is nil. Pharo's code below, unchanged"

	name ifNotNil: [ VMPrimitivePackageOverridesActive ifNotNil: [ VMPrimitivePackageOverrides packageRenamed: self ] ].
	aSymbol isEmptyOrNil ifTrue: [ self error: 'Cannot have empty or nil package name.' ].
	name := (self sanitizeName: aSymbol) asSymbol
]
