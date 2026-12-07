"
I am `CallbackKitTestPrimitives` whose `primCallbackClose:` is refused as a plugin refuses the close of an operation while one started inside its block on the same library handle is live (SQLite's statements of one connection): `CallbackKitTest>>#testRefusedCloseKeepsTheOperationLive`.
"
Class {
	#name : 'CallbackKitTestRefusingPrimitives',
	#superclass : 'CallbackKitTestPrimitives',
	#category : 'CallbackKit-Tests',
	#package : 'CallbackKit-Tests'
}

{ #category : 'primitives' }
CallbackKitTestRefusingPrimitives class >> primCallbackClose: anOperation [

	^ (CallbackKitError new operation: anOperation) signal:
		  'an operation started inside a block of this one on the same library handle is live: close it first'
]
