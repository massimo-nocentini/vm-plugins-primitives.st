"
I am the root of the errors of the callback kit. `operation` is the `CallbackKitOperation` concerned, when there is one.

- `CallbackKitAborted`: the operation was closed (`CallbackKitOperation>>#close`, from its own block, another process or a plugin's shut down) while its caller was in a block; the library call was aborted and its result discarded;
- `CallbackKitStale`: the operation was started in an earlier session of the image (the image was saved while its caller was in a block, then started again): its C stack no longer exists;
- `CallbackKitTooDeep`: 64 operations of the plugin are live (nested blocks that start operations of the same plugin, or operations held by debuggers);
- `CallbackKitBadAnswer`: a block answered a value of a kind the request does not accept (`answer`);
- `CallbackKitWrongThread`: the library called back from a thread other than the VM's;
- `CallbackKitUnavailable`: the plugin has no backend (WebAssembly, 32-bit VMs, a process with a shadow stack, `PHARO_CBK_BACKEND=none`), or the VM has not got the plugin.

I am signalled myself for the other failures of a primitive sent with an operation (an operation of another kind or library handle, an answer number that does not match the pending request, no C memory).

An error a block signals is never wrapped in me: it reaches the caller's handlers unchanged, with the block on its stack (pharo-vm, `docs/CallbackKit.md`).
"
Class {
	#name : 'CallbackKitError',
	#superclass : 'Error',
	#instVars : [
		'operation'
	],
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'testing' }
CallbackKitError >> isFromEarlierSession [
	"True when the operation was started in an earlier session of the image (CallbackKitStale)"

	^ false
]

{ #category : 'accessing' }
CallbackKitError >> operation [

	^ operation
]

{ #category : 'accessing' }
CallbackKitError >> operation: aCallbackKitOperation [

	operation := aCallbackKitOperation
]
