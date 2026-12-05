"
I am signalled when a library called back from a thread other than the VM's: the kit refuses such a call (`CBK_WRONG_THREAD`) and leaves the operation untouched; the plugin reports it, and its Smalltalk side signals me.
"
Class {
	#name : 'CallbackKitWrongThread',
	#superclass : 'CallbackKitError',
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'accessing' }
CallbackKitWrongThread >> messageText [

	^ messageText ifNil: [ 'the library called back from a thread other than the VM''s' ]
]
