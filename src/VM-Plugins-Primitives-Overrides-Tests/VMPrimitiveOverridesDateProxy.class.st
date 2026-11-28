"
I stand for another object and send it every message I do not understand, as the proxies of a library would: `VMPrimitiveOverridesDateTest` subtracts me from Dates and DateAndTimes. I understand no `respondsTo:`, so `Timespan>>#-` and `DateAndTime>>#-` ask my target through `doesNotUnderstand:`.
"
Class {
	#name : 'VMPrimitiveOverridesDateProxy',
	#superclass : 'ProtoObject',
	#instVars : [
		'target'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesDateProxy class >> on: anObject [

	^ self basicNew setTarget: anObject
]

{ #category : 'reflective operations' }
VMPrimitiveOverridesDateProxy >> doesNotUnderstand: aMessage [

	^ aMessage sendTo: target
]

{ #category : 'initialization' }
VMPrimitiveOverridesDateProxy >> setTarget: anObject [

	target := anObject
]
