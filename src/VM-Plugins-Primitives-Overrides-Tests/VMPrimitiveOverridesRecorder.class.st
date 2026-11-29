"
I stand for another object, my target: I add the selector of every message I receive to a log, then send the message to my target. `VMPrimitiveOverridesStringHashTest` passes me as a string, as the size of a string and as an initial hash to `String class>>#stringHash:initialHash:` and to Pharo's code of it: both must leave the same log.
"
Class {
	#name : 'VMPrimitiveOverridesRecorder',
	#superclass : 'ProtoObject',
	#instVars : [
		'target',
		'log'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesRecorder class >> on: anObject log: aCollection [

	^ self basicNew setTarget: anObject log: aCollection
]

{ #category : 'reflective operations' }
VMPrimitiveOverridesRecorder >> doesNotUnderstand: aMessage [

	log add: aMessage selector.
	^ aMessage sendTo: target
]

{ #category : 'initialization' }
VMPrimitiveOverridesRecorder >> setTarget: anObject log: aCollection [

	target := anObject.
	log := aCollection
]
