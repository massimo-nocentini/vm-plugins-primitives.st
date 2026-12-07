"
I answer, on my class side, what the Smalltalk sides of the callback-capable plugins ask the callback kit (pharo-vm, `plugins/CallbackKit`, `docs/CallbackKit.md`), and I keep its sessions.

The kit lets a plugin's library call back into the image in the middle of a primitive (a SQL function, a collation, a regex callout): see `CallbackKitOperation`, which runs such a primitive, and `CallbackKitRegistry`, which holds the blocks. v1 has one backend, the coroutine: the library runs on a C stack of its own and the block runs in the calling process. There is no backend on WebAssembly, on 32-bit VMs, in a process with a shadow stack (CET, GCS), or with `PHARO_CBK_BACKEND=none`: the plugin then refuses every operation and its Smalltalk side signals `CallbackKitUnavailable`.

Each plugin that uses the kit has the kit's two primitives, which its primitives class (the `primitives` of its operations) answers on its class side: `primCallbackClose: anOperation` (abort a live operation; nil when it is not live) and `primCallbackInfo` (an Array: the backend name, the live operations, the most live operations, the callbacks answered, the operations aborted, the stack size of each kind of operation, the slot layout version, the name of the stack switch; nil without the plugin).

- `backendFor: aPrimitivesClass`: `#coroutine` or `#none` (no backend, no plugin, or a plugin whose operations have another slot layout), asked once per session and plugin;
- `isAvailableFor:`, `checkAvailableFor:` (signals `CallbackKitUnavailable`);
- `infoFor: aPrimitivesClass`: `primCallbackInfo` as a Dictionary (#backend #live #maxLive #callbacks #aborts #stacks #layoutVersion #switch), or nil;
- `liveOperationsFor: aPrimitivesClass`: the number of live operations of the plugin.

I am a system class of the SessionManager: at a resuming start (`startUp: true`) the plugins hold no operation of the earlier session, so I start a new session of the operations (`CallbackKitOperation class>>#newSession`): an operation whose caller was saved in a block signals `CallbackKitStale` when the block returns (it is checked after the block; a resend that slips past that check, sent right at the restart, finds no operation with its id in the plugin, whose ids carry a nonce drawn at each start, and signals `CallbackKitStale` as well). I also forget the backends. Nothing is done at quit: the plugins' Smalltalk sides close their own live operations (sqlite.st's `closeAll`).

What it costs (pharo-vm gate G-C, native Cog VM, 2026-12-06): a callback 224 ns, a SQLite function 377 ns per row, a SQLite collation of 100,000 rows 763 ms, a PCRE2 callout 754-777 ns (the last two above the gate's 0.6 s and 0.5 us, accepted). pharo-vm's `docs/CallbackKit.md` has the rules of the kit, the fetch-time rule, the two clocks and the whole gate.
"
Class {
	#name : 'CallbackKit',
	#superclass : 'Object',
	#classVars : [
		'Backends',
		'BackendsSession'
	],
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'backends' }
CallbackKit class >> backendFor: aPrimitivesClass [
	"#coroutine when the plugin whose primitives aPrimitivesClass has can call back, else #none; asked once per session"

	| session |
	session := CallbackKitOperation currentSession.
	(Backends notNil and: [ BackendsSession == session ]) ifFalse: [
		Backends := IdentityDictionary new.
		BackendsSession := session ].
	^ Backends at: aPrimitivesClass ifAbsent: [ Backends at: aPrimitivesClass put: (self backendFromInfo: aPrimitivesClass primCallbackInfo) ]
]

{ #category : 'private' }
CallbackKit class >> backendFromInfo: anArrayOrNil [
	"#coroutine for the info of a plugin with the coroutine backend and the slot layout of CallbackKitOperation, else #none"

	(anArrayOrNil isArray and: [ anArrayOrNil size >= 7 ]) ifFalse: [ ^ #none ].
	(anArrayOrNil at: 7) = CallbackKitOperation layoutVersion ifFalse: [ ^ #none ].
	^ (anArrayOrNil at: 1) = 'coroutine'
		  ifTrue: [ #coroutine ]
		  ifFalse: [ #none ]
]

{ #category : 'backends' }
CallbackKit class >> checkAvailableFor: aPrimitivesClass [
	"Signal CallbackKitUnavailable when the plugin cannot call back"

	(self isAvailableFor: aPrimitivesClass) ifFalse: [
		CallbackKitUnavailable signal: aPrimitivesClass name , ': the plugin cannot call back on this VM (' , (self describeBackendOf: aPrimitivesClass) , ')' ]
]

{ #category : 'private' }
CallbackKit class >> describeBackendOf: aPrimitivesClass [

	^ aPrimitivesClass primCallbackInfo
		  ifNil: [ 'no plugin' ]
		  ifNotNil: [ :info |
			  (info at: 7) = CallbackKitOperation layoutVersion
				  ifTrue: [ 'backend ' , (info at: 1) ]
				  ifFalse: [ 'operation layout ' , (info at: 7) printString , ', not ' , CallbackKitOperation layoutVersion printString ] ]
]

{ #category : 'backends' }
CallbackKit class >> flushBackends [
	"Ask the plugins their backend again (after a plugin was unloaded)"

	Backends := nil
]

{ #category : 'accessing' }
CallbackKit class >> infoFor: aPrimitivesClass [
	"The kit's counters in the plugin, as a Dictionary, or nil without the plugin"

	| info dictionary |
	info := aPrimitivesClass primCallbackInfo.
	info isArray ifFalse: [ ^ nil ].
	dictionary := Dictionary new.
	#( #backend #live #maxLive #callbacks #aborts #stacks #layoutVersion #switch ) doWithIndex: [ :name :index |
		index <= info size ifTrue: [ dictionary at: name put: (info at: index) ] ].
	dictionary at: #backend put: (dictionary at: #backend) asSymbol.
	dictionary at: #stacks put: ((dictionary at: #stacks ifAbsent: [ #(  ) ]) collect: [ :pair | pair first -> pair last ]) asArray.
	^ dictionary
]

{ #category : 'class initialization' }
CallbackKit class >> initialize [

	SessionManager default registerSystemClassNamed: self name
]

{ #category : 'backends' }
CallbackKit class >> isAvailableFor: aPrimitivesClass [

	^ (self backendFor: aPrimitivesClass) == #coroutine
]

{ #category : 'accessing' }
CallbackKit class >> liveOperationsFor: aPrimitivesClass [
	"The number of live operations of the plugin (0 without it)"

	^ aPrimitivesClass primCallbackInfo
		  ifNil: [ 0 ]
		  ifNotNil: [ :info | info at: 2 ]
]

{ #category : 'system startup' }
CallbackKit class >> shutDown: quitting [
	"Nothing: the Smalltalk sides of the plugins close their own live operations at quit"
]

{ #category : 'system startup' }
CallbackKit class >> startUp: resuming [
	"At a resuming start the plugins hold no operation of the earlier session: start a new session of the operations (those of the earlier one are stale) and forget the backends"

	resuming ifFalse: [ ^ self ].
	CallbackKitOperation newSession.
	Backends := nil
]
