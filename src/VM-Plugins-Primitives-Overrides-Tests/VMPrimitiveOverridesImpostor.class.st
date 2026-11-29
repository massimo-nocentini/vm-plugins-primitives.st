"
I answer a class of my choice to `class`, a size that grows by a step of my choice at each `size`, and 97 to `basicAt:`, and I add the selector of each of these messages to a log. `VMPrimitiveOverridesStringHashTest` hashes me with `String class>>#stringHash:initialHash:` and with Pharo's code of it: the answers and the logs must be the same, whatever class I claim (an override that sends me `class` and believes me takes another way, sends me `size` again and answers another hash).
"
Class {
	#name : 'VMPrimitiveOverridesImpostor',
	#superclass : 'Object',
	#instVars : [
		'claimedClass',
		'size',
		'step',
		'log'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesImpostor class >> claiming: aClass size: anInteger step: stepInteger log: aCollection [

	^ self new setClaimedClass: aClass size: anInteger step: stepInteger log: aCollection
]

{ #category : 'accessing' }
VMPrimitiveOverridesImpostor >> basicAt: index [

	log add: #basicAt:.
	^ 97
]

{ #category : 'accessing' }
VMPrimitiveOverridesImpostor >> class [

	log add: #class.
	^ claimedClass
]

{ #category : 'printing' }
VMPrimitiveOverridesImpostor >> printOn: aStream [

	aStream nextPutAll: 'an impostor of '.
	claimedClass printOn: aStream
]

{ #category : 'initialization' }
VMPrimitiveOverridesImpostor >> setClaimedClass: aClass size: anInteger step: stepInteger log: aCollection [

	claimedClass := aClass.
	size := anInteger.
	step := stepInteger.
	log := aCollection
]

{ #category : 'accessing' }
VMPrimitiveOverridesImpostor >> size [

	| answer |
	log add: #size.
	answer := size.
	size := size + step.
	^ answer
]
