"
A stand-in for `LGitLibrary uniqueInstance` in `VMPrimitiveOverridesLibGitTest>>#testAFailureAtTheLoadIsLogged`: available or not, and whose `initializeStructures` signals an Error.
"
Class {
	#name : 'VMPrimitiveOverridesLibGitFailure',
	#superclass : 'Object',
	#instVars : [
		'available'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesLibGitFailure class >> available: aBoolean [

	^ self new setAvailable: aBoolean
]

{ #category : 'libgit2' }
VMPrimitiveOverridesLibGitFailure >> initializeStructures [

	^ self error: 'the layouts failed (VMPrimitiveOverridesLibGitFailure)'
]

{ #category : 'libgit2' }
VMPrimitiveOverridesLibGitFailure >> isAvailable [

	^ available
]

{ #category : 'initialization' }
VMPrimitiveOverridesLibGitFailure >> setAvailable: aBoolean [

	available := aBoolean
]
