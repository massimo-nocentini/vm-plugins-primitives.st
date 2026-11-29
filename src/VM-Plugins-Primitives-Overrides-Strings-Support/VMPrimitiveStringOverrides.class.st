"
I hold what the override of `String class>>#stringHash:initialHash:` shares: its switch, the wrapper of the primitive it calls and the check of that primitive. The override, and `WideString class>>#stringHash:initialHash:` and `WideSymbol class>>#stringHash:initialHash:`, are in the package `VM-Plugins-Primitives-Overrides-Strings`; my package, `VM-Plugins-Primitives-Overrides-Strings-Support`, is loaded before it.

Neither package is in an older version of `BaselineOfVMPluginsPrimitives`, and none of their methods is in an older package: loading an older version over this one leaves them as they are. This matters more here than for any other override: Monticello hashes its definitions through `String class>>#stringHash:initialHash:` (`MCMethodDefinition>>#hash`) while it loads, so that method, and every method it sends, must stay in the image whatever is loaded.

- The switch is the value of the global variable `VMPrimitiveStringHashMinimum`, which the override reads without a message: the smallest size of a ByteString or a ByteSymbol that the primitive hashes. 3 on Cog, whose JIT runs Pharo's loop on 0, 1 or 2 bytes faster than it calls the primitive; 1 elsewhere (the interpreter of the WebAssembly VM, where the primitive is faster from 1 byte); `SmallInteger maxVal`, so never, while `VMPrimitiveOverrides hidden: true`, on a VM without the `MiscPrimitivePlugin`'s `primitiveStringHash` (whose failing call would cost more than Pharo's loop on short strings), and after I am removed from the system (my `unload`). It is set when my package is loaded (`initialize`), by `hidden:` (sent by `VMPrimitiveOverrides class>>#hidden:`) and when the image starts (`startUp:`). Its value never changes an answer, only which code computes it: an image saved on another VM hashes right until `startUp:` sets it, since a primitive that fails lets Pharo's code run.
- `primStringHash:initialHash:` calls the primitive; `hasStringHash` tells whether the VM has it; `minimum` answers the switch and `minimumHidden:plugin:cogit:` computes it, for the tests.

Unloading the package `VM-Plugins-Primitives-Overrides-Strings` removes `String class>>#stringHash:initialHash:` (Monticello does not put back the method an extension replaced), which Pharo needs: see the README.
"
Class {
	#name : 'VMPrimitiveStringOverrides',
	#superclass : 'Object',
	#category : 'VM-Plugins-Primitives-Overrides-Strings-Support',
	#package : 'VM-Plugins-Primitives-Overrides-Strings-Support'
}

{ #category : 'plugins' }
VMPrimitiveStringOverrides class >> hasStringHash [
	"Whether the VM has the MiscPrimitivePlugin with primitiveStringHash"

	^ (self primStringHash: 'abc' initialHash: 0) notNil
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> hidden: aBoolean [
	"true: the override of String class>>#stringHash:initialHash: runs Pharo's code. Sent by VMPrimitiveOverrides class>>#hidden:"

	Smalltalk globals at: #VMPrimitiveStringHashMinimum put: (self
			 minimumHidden: aBoolean == true
			 plugin: (aBoolean ~~ true and: [ self hasStringHash ])
			 cogit: Smalltalk vm isRunningCogit)
]

{ #category : 'class initialization' }
VMPrimitiveStringOverrides class >> initialize [

	self update.
	SessionManager default registerUserClassNamed: self name
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> minimum [
	"The switch of the override, the value of the global variable VMPrimitiveStringHashMinimum: the smallest size of a ByteString or a ByteSymbol that the primitive hashes, SmallInteger maxVal when Pharo's code hashes them all; nil before I am initialized"

	^ Smalltalk globals at: #VMPrimitiveStringHashMinimum ifAbsent: [ nil ]
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> minimumHidden: hidden plugin: plugin cogit: cogit [
	"The value of the switch: SmallInteger maxVal (Pharo's code for every string) when hidden or without the primitive; else 3 on Cog and 1 on the interpreter. Per call of String stringHash: s initialHash: 0 (400,000 calls in Pharo 15), Pharo's loop / the primitive, in ns: on 64-bit Cog 0 bytes 21 / 80, 1 byte 51 / 80, 2 bytes 80 / 82, 3 bytes 109 / 78, 16 bytes 502 / 80; in node 0 bytes 98 / 172, 1 byte 193 / 185, 2 bytes 288 / 185, 3 bytes 370 / 185. 32-bit Cog, not measured, takes 3 too"

	(hidden or: [ plugin not ]) ifTrue: [ ^ SmallInteger maxVal ].
	^ cogit
		  ifTrue: [ 3 ]
		  ifFalse: [ 1 ]
]

{ #category : 'primitives' }
VMPrimitiveStringOverrides class >> primStringHash: aString initialHash: speciesHash [
	"The hash of the bytes of aString (an object of bytes) from speciesHash (a SmallInteger), what ByteString class>>#stringHash:initialHash: answers, or nil when the primitive failed (a VM without the MiscPrimitivePlugin, other arguments). Sent by the override of String class>>#stringHash:initialHash: for exactly a ByteString or a ByteSymbol and a SmallInteger"

	<primitive: 'primitiveStringHash' module: 'MiscPrimitivePlugin'>
	^ nil
]

{ #category : 'system startup' }
VMPrimitiveStringOverrides class >> startUp: resuming [
	"The image may start on another VM, with or without the primitive, with or without a JIT"

	self update
]

{ #category : 'class initialization' }
VMPrimitiveStringOverrides class >> unload [
	"Sent when I am removed from the system (Class>>#removeFromSystem:, before the methods of my package are removed): the switch becomes SmallInteger maxVal, so that the override runs Pharo's code and sends none of my methods; it is not removed, since the override reads it"

	Smalltalk globals at: #VMPrimitiveStringHashMinimum put: SmallInteger maxVal.
	SessionManager default unregisterClassNamed: self name
]

{ #category : 'switch' }
VMPrimitiveStringOverrides class >> update [
	"Sets the switch from VMPrimitiveOverrides hidden, the primitive of this VM and its JIT"

	self hidden: VMPrimitiveOverrides hidden
]
