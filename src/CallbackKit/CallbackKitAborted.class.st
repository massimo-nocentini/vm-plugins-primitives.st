"
I am signalled when a primitive is sent again with an operation that was closed while its caller evaluated a block: `CallbackKitOperation>>#close` sent from the block itself, from another process, or by the shut down of a plugin's Smalltalk side (a connection closed at quit while a debugger held the caller). The library call was aborted (its callbacks answered abort until it returned) and its result is discarded.
"
Class {
	#name : 'CallbackKitAborted',
	#superclass : 'CallbackKitError',
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'accessing' }
CallbackKitAborted >> messageText [

	^ messageText ifNil: [ 'the operation was closed while its caller evaluated a block: the library call was aborted' ]
]
