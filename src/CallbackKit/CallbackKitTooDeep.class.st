"
I am signalled when a primitive would start an operation while 64 operations of its plugin are live (`primCallbackInfo` reports the limit): blocks nested too deeply, each starting another operation of the same plugin, or operations held by suspended callers. The new operation was not started.
"
Class {
	#name : 'CallbackKitTooDeep',
	#superclass : 'CallbackKitError',
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'accessing' }
CallbackKitTooDeep >> messageText [

	^ messageText ifNil: [ 'too many live operations in the plugin (64 at most): blocks nested too deeply' ]
]
