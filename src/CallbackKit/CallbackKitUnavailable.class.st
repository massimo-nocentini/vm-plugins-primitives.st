"
I am signalled when an operation cannot be started: the plugin has no backend (WebAssembly, a 32-bit VM, a process run with a shadow stack (CET, GCS) or with `PHARO_CBK_BACKEND=none`), or the VM has not got the plugin. `CallbackKit class>>#backendFor:` answers `#none` then. The Smalltalk sides of the plugins signal me when a block is registered (`createFunction:`, `callout:`, ...), before any operation.
"
Class {
	#name : 'CallbackKitUnavailable',
	#superclass : 'CallbackKitError',
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'accessing' }
CallbackKitUnavailable >> messageText [

	^ messageText ifNil: [ 'the plugin cannot call back: no backend on this VM (WebAssembly, 32-bit, shadow stacks), or no plugin' ]
]
