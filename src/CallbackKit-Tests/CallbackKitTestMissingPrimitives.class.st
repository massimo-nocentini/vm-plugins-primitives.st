"
I am `CallbackKitTestPrimitives` with the primitives of a plugin that no VM has (`CallbackKitNoSuchPlugin`): `CallbackKitTest>>#testUnavailableWithoutThePlugin` checks that its operations signal `CallbackKitUnavailable`.
"
Class {
	#name : 'CallbackKitTestMissingPrimitives',
	#superclass : 'CallbackKitTestPrimitives',
	#category : 'CallbackKit-Tests',
	#package : 'CallbackKit-Tests'
}

{ #category : 'primitives' }
CallbackKitTestMissingPrimitives class >> primCallN: n tag: tag op: op [

	<primitive: 'primitiveCallN' module: 'CallbackKitNoSuchPlugin' error: ec>
	^ op failed: ec
]

{ #category : 'primitives' }
CallbackKitTestMissingPrimitives class >> primCallbackClose: anOperation [

	<primitive: 'primitiveCallbackClose' module: 'CallbackKitNoSuchPlugin' error: ec>
	^ nil
]

{ #category : 'primitives' }
CallbackKitTestMissingPrimitives class >> primCallbackInfo [

	<primitive: 'primitiveCallbackInfo' module: 'CallbackKitNoSuchPlugin' error: ec>
	^ nil
]
