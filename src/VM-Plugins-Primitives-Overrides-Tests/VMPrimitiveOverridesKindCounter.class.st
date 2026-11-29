"
I count the isKindOf: I am sent, and answer them as Object does: `VMPrimitiveOverridesSpecialSelectorTest>>#testReferencesToCounters` looks for my references.
"
Class {
	#name : 'VMPrimitiveOverridesKindCounter',
	#superclass : 'Object',
	#instVars : [
		'count'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'accessing' }
VMPrimitiveOverridesKindCounter >> count [

	^ count ifNil: [ 0 ]
]

{ #category : 'testing' }
VMPrimitiveOverridesKindCounter >> isKindOf: aClass [

	count := self count + 1.
	^ super isKindOf: aClass
]
