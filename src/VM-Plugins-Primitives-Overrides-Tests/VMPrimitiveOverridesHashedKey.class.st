"
A key of a hashed collection with the hash it is given, for `VMPrimitiveOverridesCollectionTest`: two of us are equal when their hashes are equal, and every `=` sent to one of us adds 1 to the first slot of its counter (an Array), so that a test counts the probes of linear probing (`Dictionary>>#scanFor:` compares the key of each association it passes).
"
Class {
	#name : 'VMPrimitiveOverridesHashedKey',
	#superclass : 'Object',
	#instVars : [
		'hash',
		'counter'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesHashedKey class >> hash: anInteger counter: anArray [

	^ self new setHash: anInteger counter: anArray
]

{ #category : 'comparing' }
VMPrimitiveOverridesHashedKey >> = other [

	counter at: 1 put: (counter at: 1) + 1.
	^ other class == self class and: [ hash = other hash ]
]

{ #category : 'comparing' }
VMPrimitiveOverridesHashedKey >> hash [

	^ hash
]

{ #category : 'printing' }
VMPrimitiveOverridesHashedKey >> printOn: aStream [

	aStream nextPutAll: 'key '; print: hash
]

{ #category : 'initialization' }
VMPrimitiveOverridesHashedKey >> setHash: anInteger counter: anArray [

	hash := anInteger.
	counter := anArray
]
