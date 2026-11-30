"
I am a ProtoObject that answers `Object` to `class`, as a proxy may, and counts the messages I do not understand, answering false to each: `VMPrimitiveOverridesSpecialSelectorTest>>#testReferencesToAClassLiar` looks for my references. Read my count with `thisContext object: aLiar instVarAt: 1`.
"
Class {
	#name : 'VMPrimitiveOverridesClassLiar',
	#superclass : 'ProtoObject',
	#instVars : [
		'count'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'accessing' }
VMPrimitiveOverridesClassLiar >> class [
	"Not my class"

	^ Object
]

{ #category : 'reflective operations' }
VMPrimitiveOverridesClassLiar >> doesNotUnderstand: aMessage [

	count := (count ifNil: [ 0 ]) + 1.
	^ false
]
