Extension { #name : 'PackageOrganizer' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
PackageOrganizer >> basicRegisterPackage: aPackage [
	"A new package is now available and declared in the receiver. Note that it is a low level implementation method since it does not deal with package contained information and does not update the related mapping tables."

	"Override of Pharo's method (Kernel-CodeModel): the index of the names of my packages that #packageMatchingExtensionName: reads is dropped first (VMPrimitiveOverrides class>>#packagesChanged:). Pharo's code below, unchanged"

	VMPrimitiveOverrides packagesChanged: packages.
	^ packages at: aPackage name asSymbol put: aPackage
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
PackageOrganizer >> basicUnregisterPackage: aPackage [
	"Unregister the specified package from the list of registered packages. Raise the PackageRemoved announcement. This is a low level action. It does not unregister the back pointer from classes to packages or any other information managed by the organizer"

	"Override of Pharo's method (Kernel-CodeModel): the index of the names of my packages that #packageMatchingExtensionName: reads is dropped first (VMPrimitiveOverrides class>>#packagesChanged:). Pharo's code below, unchanged"

	VMPrimitiveOverrides packagesChanged: packages.
	^ packages removeKey: aPackage name ifAbsent: [  ]
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
PackageOrganizer >> packageMatchingExtensionName: anExtensionName [
	"I try to find a package matching the string. The priority is given to a package having the same name case insensitive. If I don't find it, I'm stripping everything following the last dash and I retry to find the package. If non is found after all dashes are stripped, I return nil.
	
	This is useful when trying to find a package from a protocol name since we can add some dashes to protocol names after the package name. Or to find a package fron it's category until the categories are removed from the system."

	"Override of Pharo's method (Kernel-CodeModel): after the lookup of the name in my dictionary, the name ignoring the case, then each part of it before a $-, from the longest, are looked up in an index of the names of my packages, their characters mapped through CaseInsensitiveOrder as #sameAs: and #beginsWith:caseSensitive: map them (VMPrimitiveOverrides class>>#packageMatchingExtensionName:in:); the code below compares the name with every package, twice when none has the name. The index is dropped when a package is registered, unregistered or renamed, and built again at the second lookup after that. Pharo's code below, unchanged, answers the first lookup after a change, the names that are not ByteStrings or ByteSymbols, and the names that two of my packages have ignoring the case (it answers the first one it meets); also when VMPrimitiveOverrides hidden is true"

	| tmpPackageName |
	(VMPrimitiveOverrides packageMatchingExtensionName: anExtensionName in: packages) in: [ :answer | answer == VMPrimitiveOverrides ifFalse: [ ^ answer ] ].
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
