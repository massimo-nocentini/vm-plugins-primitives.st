Extension { #name : 'PackageOrganizer' }

{ #category : '*VM-Plugins-Primitives-Overrides-Packages' }
PackageOrganizer >> basicRegisterPackage: aPackage [
	"A new package is now available and declared in the receiver. Note that it is a low level implementation method since it does not deal with package contained information and does not update the related mapping tables."

	"Override of Pharo's method (Kernel-CodeModel): the name of aPackage is added first to the index of the names of my packages that #packageMatchingExtensionName: reads, when the index is about my packages (VMPrimitivePackageOverrides class>>#package:registeredIn:), also while VMPrimitiveOverrides is hidden; nothing is sent when the switch VMPrimitivePackageOverridesActive is nil (VM-Plugins-Primitives-Overrides-Packages-Support removed). Pharo's code below, unchanged"

	VMPrimitivePackageOverridesActive ifNotNil: [ VMPrimitivePackageOverrides package: aPackage registeredIn: packages ].
	^ packages at: aPackage name asSymbol put: aPackage
]

{ #category : '*VM-Plugins-Primitives-Overrides-Packages' }
PackageOrganizer >> basicUnregisterPackage: aPackage [
	"Unregister the specified package from the list of registered packages. Raise the PackageRemoved announcement. This is a low level action. It does not unregister the back pointer from classes to packages or any other information managed by the organizer"

	"Override of Pharo's method (Kernel-CodeModel): the name of aPackage is removed first from the index of the names of my packages that #packageMatchingExtensionName: reads, when the index is about my packages (VMPrimitivePackageOverrides class>>#package:unregisteredFrom:), also while VMPrimitiveOverrides is hidden; nothing is sent when the switch VMPrimitivePackageOverridesActive is nil. Pharo's code below, unchanged"

	VMPrimitivePackageOverridesActive ifNotNil: [ VMPrimitivePackageOverrides package: aPackage unregisteredFrom: packages ].
	^ packages removeKey: aPackage name ifAbsent: [  ]
]

{ #category : '*VM-Plugins-Primitives-Overrides-Packages' }
PackageOrganizer >> packageMatchingExtensionName: anExtensionName [
	"I try to find a package matching the string. The priority is given to a package having the same name case insensitive. If I don't find it, I'm stripping everything following the last dash and I retry to find the package. If non is found after all dashes are stripped, I return nil.
	
	This is useful when trying to find a package from a protocol name since we can add some dashes to protocol names after the package name. Or to find a package fron it's category until the categories are removed from the system."

	"Override of Pharo's method (Kernel-CodeModel): the name ignoring the case (which also finds the package of the name, without making the name a Symbol), then each part of it before a $-, from the longest, are looked up in an index of the names of my packages, their characters mapped through CaseInsensitiveOrder as #sameAs: and #beginsWith:caseSensitive: map them (VMPrimitivePackageOverrides class>>#packageMatchingExtensionName:in:of:); the code below compares the name with every package, twice when none has the name. Before the index is built, the name is first looked up in my dictionary, as the code below begins; the index is built at the second lookup in my packages that does not find the name there, kept up to date by #basicRegisterPackage: and #basicUnregisterPackage:, and dropped by Package>>#name: of a registered package. There is one index, about one organizer, kept while other organizers are looked up. When the index cannot answer (the first lookup, a lookup in another organizer while that index is built, the names that two of my packages have ignoring the case, of which the code below answers the first one it meets, a change of the index by another process during the lookup), the name is looked up in my dictionary, and the code below answers from its lookup of the packages ignoring the case on, without looking the name up again. The code below, unchanged, answers it all for the names that are not ByteStrings or ByteSymbols and in subclasses (without a message), and unless the switch VMPrimitivePackageOverridesActive is true (VMPrimitiveOverrides hidden: true makes it false)"

	| tmpPackageName |
	(VMPrimitivePackageOverridesActive == true and: [ self class == PackageOrganizer and: [ anExtensionName class == ByteString or: [ anExtensionName class == ByteSymbol ] ] ]) ifTrue: [
		tmpPackageName := VMPrimitivePackageOverrides packageMatchingExtensionName: anExtensionName in: packages of: self.
		tmpPackageName == VMPrimitivePackageOverrides ifFalse: [ ^ tmpPackageName ] ].
	"we first look if their is a package matching exactly the name specified"
	self packageNamed: anExtensionName ifPresent: [ :package | ^ package ].

	"if no package was found, we try to find one matching the begining of the name specified"
	tmpPackageName := ''.
	self packageNames do: [ :aSymbol |
		(anExtensionName beginsWith: aSymbol asString , '-' caseSensitive: false) ifTrue: [ "we keep the longest package name found"
			aSymbol size > tmpPackageName size ifTrue: [ tmpPackageName := aSymbol ] ] ].

	^ tmpPackageName = ''
		  ifTrue: [ nil ]
		  ifFalse: [ self packageNamed: tmpPackageName ]
]
