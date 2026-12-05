"
I answer, on my class side, the questions about the VM that the Smalltalk sides of several plugins share (pharo-vm, `docs/PluginServices.md`).

- `mayWait`: whether a process may block now, waiting for the VM to finish some work (an asynchronous job, a fetch). On WebAssembly it is the primitive `primitiveMayWait` of the `WebHostPlugin`, which answers false while any FFI callback runs (a VM-global answer: every process is refused then, since no slice can end and nothing could wake the waiter); natively, where that plugin does not exist, always true.
- `checkMayWait` signals `VMWaitInCallback` when `mayWait` is false.

Whether the VM has the primitive is looked up once per session (`hasMayWaitPrimitive`), so that a native VM does not look for the `WebHostPlugin` library at every wait. `mayWait:during:` fixes the answer while a block runs, for the tests.
"
Class {
	#name : 'VMServices',
	#superclass : 'Object',
	#classVars : [
		'MayWaitOverride',
		'MayWaitPrimitive',
		'MayWaitSession'
	],
	#category : 'VM-Plugins-Services',
	#package : 'VM-Plugins-Services'
}

{ #category : 'waiting' }
VMServices class >> checkMayWait [
	"Signal VMWaitInCallback when no process may wait now (WebAssembly, inside an FFI callback)"

	self mayWait ifFalse: [ VMWaitInCallback signal ]
]

{ #category : 'waiting' }
VMServices class >> hasMayWaitPrimitive [
	"Whether the VM has the primitive primitiveMayWait of the WebHostPlugin (WebAssembly), looked up once per session"

	MayWaitSession == Smalltalk session ifFalse: [
		MayWaitPrimitive := self primMayWait notNil.
		MayWaitSession := Smalltalk session ].
	^ MayWaitPrimitive
]

{ #category : 'waiting' }
VMServices class >> mayWait [
	"True when a process may block now waiting for the VM: always natively; on WebAssembly false while any FFI callback runs"

	MayWaitOverride ifNotNil: [ :answer | ^ answer ].
	self hasMayWaitPrimitive ifFalse: [ ^ true ].
	^ self primMayWait ifNil: [ true ]
]

{ #category : 'testing' }
VMServices class >> mayWait: aBooleanOrNil during: aBlock [
	"The value of aBlock, while mayWait answers aBooleanOrNil (nil: the VM's answer), for the tests"

	| saved |
	saved := MayWaitOverride.
	MayWaitOverride := aBooleanOrNil.
	^ aBlock ensure: [ MayWaitOverride := saved ]
]

{ #category : 'primitives' }
VMServices class >> primMayWait [
	"The answer of the WebHostPlugin (WebAssembly): false inside an FFI callback; nil when the VM has not got that plugin"

	<primitive: 'primitiveMayWait' module: 'WebHostPlugin' error: ec>
	^ nil
]
