"
I am signalled when an operation of an earlier session of the image is used: the image was saved while the caller of the operation evaluated one of its blocks, and started again. The block goes on after the restart, but the operation's C stack (and the library handle it worked on) belonged to the earlier process. `CallbackKit class>>#startUp:` starts a new session of operations, so that no primitive is sent with the id of an earlier one.
"
Class {
	#name : 'CallbackKitStale',
	#superclass : 'CallbackKitError',
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'testing' }
CallbackKitStale >> isFromEarlierSession [

	^ true
]

{ #category : 'accessing' }
CallbackKitStale >> messageText [

	^ messageText ifNil: [ 'the operation belongs to an earlier session of the image (saved while its caller was in a block)' ]
]
