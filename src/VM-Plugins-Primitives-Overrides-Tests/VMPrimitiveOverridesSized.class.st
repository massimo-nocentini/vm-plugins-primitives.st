"
I am an object that answers any object to `size` and 65 to `basicAt:`. `VMPrimitiveOverridesStringHashTest` hashes me with `String class>>#stringHash:initialHash:`: for any size I answer, the override must answer, or raise, what Pharo's code does.
"
Class {
	#name : 'VMPrimitiveOverridesSized',
	#superclass : 'Object',
	#instVars : [
		'size'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesSized class >> size: anObject [

	^ self new setSize: anObject
]

{ #category : 'accessing' }
VMPrimitiveOverridesSized >> basicAt: index [

	^ 65
]

{ #category : 'printing' }
VMPrimitiveOverridesSized >> printOn: aStream [

	aStream nextPutAll: 'a sized object of size '.
	size printOn: aStream
]

{ #category : 'initialization' }
VMPrimitiveOverridesSized >> setSize: anObject [

	size := anObject
]

{ #category : 'accessing' }
VMPrimitiveOverridesSized >> size [

	^ size
]
