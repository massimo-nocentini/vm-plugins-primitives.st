"
I am signalled when a block answered a value of a kind its request does not accept (an Object where a number is expected, an Integer beyond 64 bits, a Float for an integer, ...). `answer` is that value. The operation is closed (its library call aborted) before I am signalled.
"
Class {
	#name : 'CallbackKitBadAnswer',
	#superclass : 'CallbackKitError',
	#instVars : [
		'answer'
	],
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'accessing' }
CallbackKitBadAnswer >> answer [

	^ answer
]

{ #category : 'accessing' }
CallbackKitBadAnswer >> answer: anObject [

	answer := anObject
]

{ #category : 'accessing' }
CallbackKitBadAnswer >> messageText [

	^ messageText ifNil: [ 'a block answered a value of a kind its request does not accept: a ' , answer class name ]
]
