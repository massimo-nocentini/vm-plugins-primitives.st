"
I am a ReadStream that counts the times it is sent `position:`: the seeks that a `ZnBufferedReadStream` on me makes (`VMPrimitiveOverridesSourcesTest>>#testKeepBufferSeeksOnlyInTheBuffer`).
"
Class {
	#name : 'VMPrimitiveOverridesCountingReadStream',
	#superclass : 'ReadStream',
	#instVars : [
		'seeks'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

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
