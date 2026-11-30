"
A RunArray that counts one more element than its runs hold, for `VMPrimitiveOverridesRunArrayTest>>#testSubclass`: Pharo's `RunArray>>#copyReplaceFrom:to:with:` asks `self size`, so its answer for me differs from one computed from my runs.
"
Class {
	#name : 'VMPrimitiveOverridesRunArray',
	#superclass : 'RunArray',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'accessing' }
VMPrimitiveOverridesRunArray >> size [

	^ super size + 1
]
