"
I count the class I am sent, and answer my class: `VMPrimitiveOverridesSpecialSelectorTest>>#testReferencesToCounters` looks for my references (Object's isKindOf: sends me class).
"
Class {
	#name : 'VMPrimitiveOverridesClassCounter',
	#superclass : 'Object',
	#instVars : [
		'count'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'accessing' }
VMPrimitiveOverridesClassCounter >> class [

	count := self count + 1.
	^ super class
]

{ #category : 'accessing' }
VMPrimitiveOverridesClassCounter >> count [

	^ count ifNil: [ 0 ]
]
