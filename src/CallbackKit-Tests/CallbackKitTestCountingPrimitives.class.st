"
I am `CallbackKitTestPrimitives` counting the sends of `primCallN:tag:op:` and of the kit's `primCallbackResume:answer:`: `CallbackKitTest>>#testRunResumesWithTheLighterPrimitive`.
"
Class {
	#name : 'CallbackKitTestCountingPrimitives',
	#superclass : 'CallbackKitTestPrimitives',
	#classInstVars : [
		'callNSends',
		'resumeSends'
	],
	#category : 'CallbackKit-Tests',
	#package : 'CallbackKit-Tests'
}

{ #category : 'counting' }
CallbackKitTestCountingPrimitives class >> callNSends [

	^ callNSends ifNil: [ 0 ]
]

{ #category : 'primitives' }
CallbackKitTestCountingPrimitives class >> primCallN: n tag: tag op: op [

	callNSends := self callNSends + 1.
	^ super primCallN: n tag: tag op: op
]

{ #category : 'primitives' }
CallbackKitTestCountingPrimitives class >> primCallbackResume: op answer: anObject [

	resumeSends := self resumeSends + 1.
	^ super primCallbackResume: op answer: anObject
]

{ #category : 'counting' }
CallbackKitTestCountingPrimitives class >> reset [

	callNSends := resumeSends := 0
]

{ #category : 'counting' }
CallbackKitTestCountingPrimitives class >> resumeSends [

	^ resumeSends ifNil: [ 0 ]
]
