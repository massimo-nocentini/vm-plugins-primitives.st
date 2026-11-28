"
I am a ReadStream that counts the times it is sent `position` and `position:`: the ftells and the seeks that a `ZnBufferedReadStream` on me makes (`VMPrimitiveOverridesSourcesTest>>#testPositionKeepingBuffer`).
"
Class {
	#name : 'VMPrimitiveOverridesCountingReadStream',
	#superclass : 'ReadStream',
	#instVars : [
		'seeks',
		'ftells'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'accessing' }
VMPrimitiveOverridesCountingReadStream >> ftells [
	"How many times I was sent position"

	^ ftells ifNil: [ 0 ]
]

{ #category : 'positioning' }
VMPrimitiveOverridesCountingReadStream >> position [

	ftells := self ftells + 1.
	^ super position
]

{ #category : 'testing' }
VMPrimitiveOverridesCountingReadStream >> isBinary [
	"I stream over bytes"

	^ true
]

{ #category : 'positioning' }
VMPrimitiveOverridesCountingReadStream >> position: anInteger [

	seeks := self seeks + 1.
	^ super position: anInteger
]

{ #category : 'accessing' }
VMPrimitiveOverridesCountingReadStream >> seeks [
	"How many times I was sent position:"

	^ seeks ifNil: [ 0 ]
]
