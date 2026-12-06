"
I hold, on my class side, the primitives of the `CallbackKitTestPlugin` of the VM (pharo-vm, `plugins/CallbackKitTestPlugin`), the test vehicle of the callback kit, and a small facade over them (`callN:do:`, `nest:fanout:do:`, ...), which runs each primitive with a `CallbackKitOperation` as a plugin's Smalltalk side does.

Natively the plugin is external and has the coroutine backend; on WebAssembly it is built in and refuses every operation (`CallbackKitUnavailable`). Every primitive that calls back takes the operation last; a failure that concerns the operation is signalled by `CallbackKitOperation>>#failed:`.

- `primCallN: n tag: tag op: op`: n callbacks of `{i}`, i = 1 .. n, each answering an Integer of 64 bits; answers the sum of the answers;
- `primCallArgs: case tag: tag accept: accept op: op`: one callback with the values of case (0: every kind of value with its edges; 1: none; 2: 1000 integers; 3: 300 strings), answered with a value of a kind in accept (a set of `1 << kind`: 0 nil, 1 Boolean, 2 Integer, 3 Float, 4 UTF-8 text, 5 Latin-1 text, 6 UCS-4 text, 7 bytes, 8 integers); answers `{kind. value}`, the answer converted to C and back;
- `primNest: depth fanout: k tag: tag op: op`: k callbacks of `{depth. j}`, j = 1 .. k, answering Integers, which it sums; a block may start another operation;
- `primDepth: bytes tag: tag op: op`: recurses in C down to about bytes of the operation's stack and calls back `{bytes}` there; answers `{answer. bytes of the stack used. stack size}`;
- `primSink: n into: values tag: tag every: k bigBytes: b op: op`: writes n new objects into values (a LargePositiveInteger, a BoxedFloat64, a ByteString and an Array, in turn) from the operation's stack, and after every k of them calls back `{i. a ByteArray of b bytes}`, answered with i; answers n;
- `primWrongThread: tag op: op`: a thread calls back (refused: 3, `CBK_WRONG_THREAD`), then the library calls back `{2}`; answers `{the thread's status. the answer}`;
- `primCallbackClose:`, `primCallbackInfo`, `primCallbackResume:answer:`: the kit's three (`CallbackKitOperation>>#run:` resumes with the last).
"
Class {
	#name : 'CallbackKitTestPrimitives',
	#superclass : 'Object',
	#category : 'CallbackKit-Tests',
	#package : 'CallbackKit-Tests'
}

{ #category : 'facade' }
CallbackKitTestPrimitives class >> callArgs: case accept: accept do: aBlock [
	"{kind. value}: aBlock's answer to the values of case, converted to C as a kind of accept and back"

	| op |
	op := self operationFor: aBlock.
	^ op run: [ self primCallArgs: case tag: 1 accept: accept op: op ]
]

{ #category : 'facade' }
CallbackKitTestPrimitives class >> callN: n do: aBlock [
	"The sum of the answers of aBlock to 1 .. n, each asked by the library"

	| op |
	op := self operationFor: aBlock.
	^ op run: [ self primCallN: n tag: 1 op: op ]
]

{ #category : 'facade' }
CallbackKitTestPrimitives class >> depth: bytes do: aBlock [

	| op |
	op := self operationFor: aBlock.
	^ op run: [ self primDepth: bytes tag: 1 op: op ]
]

{ #category : 'facade' }
CallbackKitTestPrimitives class >> nest: depth fanout: k do: aBlock [
	"The sum of the answers of aBlock to {depth. j}, j = 1 .. k"

	| op |
	op := self operationFor: aBlock.
	^ op run: [ self primNest: depth fanout: k tag: 1 op: op ]
]

{ #category : 'facade' }
CallbackKitTestPrimitives class >> operationFor: aBlock [
	"A fresh operation whose requests of tag 1 evaluate aBlock"

	^ CallbackKitOperation primitives: self registry: (CallbackKitRegistry with: aBlock)
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primCallArgs: case tag: tag accept: accept op: op [

	<primitive: 'primitiveCallArgs' module: 'CallbackKitTestPlugin' error: ec>
	^ op failed: ec
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primCallN: n tag: tag op: op [

	<primitive: 'primitiveCallN' module: 'CallbackKitTestPlugin' error: ec>
	^ op failed: ec
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primCallbackClose: anOperation [
	"Abort the live operation anOperation: the result of its library call, or nil when it is not live (or without the plugin)"

	<primitive: 'primitiveCallbackClose' module: 'CallbackKitTestPlugin' error: ec>
	ec == #'not found' ifTrue: [ ^ nil ].
	ec == #'inappropriate operation' ifTrue: [
		^ (CallbackKitError new operation: anOperation) signal:
			  'an operation started inside a block of this one on the same library handle is live: close it first' ].
	^ CallbackKitError signal: 'primitiveCallbackClose failed: ' , ec printString
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primCallbackInfo [
	"The kit's Array of the plugin, or nil without the plugin"

	<primitive: 'primitiveCallbackInfo' module: 'CallbackKitTestPlugin' error: ec>
	^ nil
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primCallbackResume: op answer: anObject [
	"The kit's lighter resume: anObject is the answer of op's pending request; answers op at the next request, else what op's primitive answers at its end"

	<primitive: 'primitiveCallbackResume' module: 'CallbackKitTestPlugin' error: ec>
	^ op failed: ec
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primDepth: bytes tag: tag op: op [

	<primitive: 'primitiveDepth' module: 'CallbackKitTestPlugin' error: ec>
	^ op failed: ec
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primNest: depth fanout: k tag: tag op: op [

	<primitive: 'primitiveNest' module: 'CallbackKitTestPlugin' error: ec>
	^ op failed: ec
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primSink: n into: values tag: tag every: k bigBytes: b op: op [

	<primitive: 'primitiveSink' module: 'CallbackKitTestPlugin' error: ec>
	^ op failed: ec
]

{ #category : 'primitives' }
CallbackKitTestPrimitives class >> primWrongThread: tag op: op [

	<primitive: 'primitiveWrongThread' module: 'CallbackKitTestPlugin' error: ec>
	^ op failed: ec
]

{ #category : 'facade' }
CallbackKitTestPrimitives class >> sink: n into: values every: k bigBytes: b do: aBlock [

	| op |
	op := self operationFor: aBlock.
	^ op run: [ self primSink: n into: values tag: 1 every: k bigBytes: b op: op ]
]

{ #category : 'facade' }
CallbackKitTestPrimitives class >> wrongThreadDo: aBlock [
	"Run primWrongThread: with aBlock; signal CallbackKitWrongThread when the plugin reports that the thread's call back was refused (always), else answer {status. answer}"

	| op result |
	op := self operationFor: aBlock.
	result := op run: [ self primWrongThread: 1 op: op ].
	(result first = 3) ifTrue: [ ^ (CallbackKitWrongThread new operation: op) signal ].
	^ result
]
