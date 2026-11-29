"
I stand for the environment of a `PackageOrganizer` of `VMPrimitiveOverridesPackageTest`: I answer an `Announcer` of my own to `codeChangeAnnouncer`, so that `addPackage:`, `removePackage:` and `renamePackage:to:` of that organizer announce nothing to the system.
"
Class {
	#name : 'VMPrimitiveOverridesEnvironment',
	#superclass : 'Object',
	#instVars : [
		'announcer'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'accessing' }
VMPrimitiveOverridesEnvironment >> codeChangeAnnouncer [

	^ announcer ifNil: [ announcer := Announcer new ]
]
