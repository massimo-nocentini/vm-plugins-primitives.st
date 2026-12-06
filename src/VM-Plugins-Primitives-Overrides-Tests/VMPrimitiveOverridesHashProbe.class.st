"
An element for `VMPrimitiveOverridesCollectionTest>>#testSelectionsPast64Elements`: its `hash` (that of its id) first sends its block `value: self`, which may raise; two of us are equal when their ids are equal.
"
Class {
	#name : 'VMPrimitiveOverridesHashProbe',
	#superclass : 'Object',
	#instVars : [
		'id',
		'onHash'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesHashProbe class >> id: anInteger onHash: aBlock [

	^ self new setId: anInteger onHash: aBlock
]

{ #category : 'comparing' }
VMPrimitiveOverridesHashProbe >> = other [

	^ other class == self class and: [ id = other id ]
]

{ #category : 'comparing' }
VMPrimitiveOverridesHashProbe >> hash [

	onHash value: self.
	^ id hash
]

{ #category : 'accessing' }
VMPrimitiveOverridesHashProbe >> id [

	^ id
]

{ #category : 'initialization' }
VMPrimitiveOverridesHashProbe >> setId: anInteger onHash: aBlock [

	id := anInteger.
	onHash := aBlock
]
