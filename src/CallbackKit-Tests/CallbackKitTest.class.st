"
I test the package `CallbackKit` over the `CallbackKitTestPlugin` of the VM (`CallbackKitTestPrimitives`): calls and values of every kind, nesting (2^12 calls at 12 levels) up to the 64 live operations, errors in a block (seen by the caller's handlers, with the block on the stack; Proceed returning into the block), non-local returns, `terminate` of the caller in a block (also at any moment), the Restart in the debugger of `answerPendingRequest` and of `run:`, a close from the block or from another process, a simulated restart of the image (`CallbackKit startUp: true` in a block: `CallbackKitStale`), 300,000 calls with scavenges in the block, objects made on the operation's stack, requests that need old space to grow, destinations forwarded by `becomeForward:`, Mutexes, two processes, and a call back from another thread. The real save and restart are run by pharo-vm's `tests/callbackkit/restart.st`.

The tests that need a backend skip without one (`requireBackend`): on WebAssembly, where only `testUnavailable` and `testUnavailableWithoutThePlugin` run. Every test that runs an operation ends with no live operation in the plugin.
"
Class {
	#name : 'CallbackKitTest',
	#superclass : 'TestCase',
	#instVars : [
		'operations'
	],
	#category : 'CallbackKit-Tests',
	#package : 'CallbackKit-Tests'
}

{ #category : 'accessing' }
CallbackKitTest class >> defaultTimeLimit [

	^ 120 seconds
]

{ #category : 'helpers' }
CallbackKitTest >> assertNoLiveOperation [

	self assert: self live equals: 0
]

{ #category : 'helpers' }
CallbackKitTest >> callbacks [
	"The callbacks the plugin's operations answered so far"

	^ (CallbackKit infoFor: self prims) at: #callbacks
]

{ #category : 'helpers' }
CallbackKitTest >> contextOf: aCompiledMethod above: aContext [
	"The first context of aCompiledMethod (not of one of its blocks) among aContext and its senders"

	| context |
	context := aContext.
	[ context isNil or: [ context method == aCompiledMethod ] ] whileFalse: [ context := context sender ].
	^ context
]

{ #category : 'helpers' }
CallbackKitTest >> live [

	^ CallbackKit liveOperationsFor: self prims
]

{ #category : 'helpers' }
CallbackKitTest >> methodsAbove: aContext [
	"The home methods of aContext and its senders"

	| context methods |
	methods := OrderedCollection new.
	context := aContext.
	[ context isNil ] whileFalse: [
		methods add: context homeMethod.
		context := context sender ].
	^ methods
]

{ #category : 'helpers' }
CallbackKitTest >> operationFor: aBlock [
	"A fresh operation of the test plugin whose requests evaluate aBlock, closed by tearDown"

	^ operations add: (self prims operationFor: aBlock)
]

{ #category : 'helpers' }
CallbackKitTest >> prims [

	^ CallbackKitTestPrimitives
]

{ #category : 'helpers' }
CallbackKitTest >> requireBackend [

	(CallbackKit isAvailableFor: self prims) ifFalse: [ self skip: 'the CallbackKitTestPlugin has no backend on this VM (or the VM has not got it)' ]
]

{ #category : 'helpers' }
CallbackKitTest >> returnAt: k [
	"Run 10 calls whose block returns from this method at the k-th"

	^ self prims callN: 10 do: [ :i |
		  i = k ifTrue: [ ^ #returned ].
		  i ]
]

{ #category : 'running' }
CallbackKitTest >> setUp [

	super setUp.
	operations := OrderedCollection new
]

{ #category : 'running' }
CallbackKitTest >> tearDown [

	operations do: [ :each | [ self prims primCallbackClose: each ] on: Error do: [ :error | error return: nil ] ].
	super tearDown
]

{ #category : 'tests' }
CallbackKitTest >> testAnswersOfEveryKind [
	"Each answer converted to C, as a kind the request accepts, and back"

	self requireBackend.
	{
		{ 5. 1 << 2. 5 }.
		{ -5. 1 << 3. -5.0 }.
		{ (2 raisedTo: 63) - 1. 1 << 2. (2 raisedTo: 63) - 1 }.
		{ (2 raisedTo: 63) negated. 1 << 2. (2 raisedTo: 63) negated }.
		{ Float infinity. 1 << 3. Float infinity }.
		{ nil. 1 << 0. nil }.
		{ true. 1 << 1. true }.
		{ 'caf' , (String with: (Character value: 16rE9)). 1 << 5. 'caf' , (String with: (Character value: 16rE9)) }.
		{ 'caf' , (String with: (Character value: 16rE9)). 1 << 4. 'caf' , (String with: (Character value: 16rE9)) }.
		{ #abc. 1 << 5. 'abc' }.
		{ 'a' , (String with: (Character value: 16r3B1)). 1 << 6. 'a' , (String with: (Character value: 16r3B1)) }.
		{ 'a' , (String with: (Character value: 16r3B1)). 1 << 4. 'a' , (String with: (Character value: 16r3B1)) }.
		{ #[ 0 1 2 ]. 1 << 7. #[ 0 1 2 ] }.
		{ { 1. 2 raisedTo: 62. -3 }. 1 << 8. { 1. 2 raisedTo: 62. -3 } } } do: [ :case |
		self assert: ((self prims callArgs: 1 accept: (case at: 2) do: [ case first ]) at: 2) equals: case third ].
	self assert: ((self prims callArgs: 1 accept: 1 << 3 do: [ Float negativeZero ]) at: 2) signBit equals: 1.
	self assert: ((self prims callArgs: 1 accept: 1 << 3 do: [ Float nan ]) at: 2) isNaN.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testBadAnswer [
	"A block's answer of a kind the request does not accept: CallbackKitBadAnswer, the operation closed (before the signal, so that a Proceed leaves none live)"

	self requireBackend.
	{ Object new. 2 raisedTo: 64. 2.5. $a. #( 1 nil ) } do: [ :bad |
		| op error |
		op := self operationFor: [ bad ].
		error := [ op run: [ self prims primCallArgs: 1 tag: 1 accept: 1 << 2 | (1 << 8) op: op ] ]
			         on: CallbackKitError
			         do: [ :e | e ].
		self assert: error class equals: CallbackKitBadAnswer.
		self assert: error operation identicalTo: op.
		self assert: error answer identicalTo: bad.
		self deny: op isLive.
		self assertNoLiveOperation ].
	"proceeded (as from a debugger): the primitive's method answers the value, the operation is closed already"
	self
		assert: ([ self prims callArgs: 1 accept: 1 << 2 do: [ Object new ] ]
				 on: CallbackKitBadAnswer
				 do: [ :e | e resumeUnchecked: #proceeded ])
		equals: #proceeded.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testCallN [

	| op |
	self requireBackend.
	self assert: (self prims callN: 1000 do: [ :i | i ]) equals: 500500.
	self assert: (self prims callN: 0 do: [ :i | self fail ]) equals: 0.
	op := self operationFor: [ :i | i * 2 ].
	self assert: (op run: [ self prims primCallN: 10 tag: 1 op: op ]) equals: 110.
	self assert: op id equals: 0.
	self deny: op isLive.
	"an operation is fresh again once its primitive returned"
	self assert: (op run: [ self prims primCallN: 10 tag: 1 op: op ]) equals: 110.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testResumeChecksItsOperation [
	"primCallbackResume:answer: resumes a live operation only: a fresh one (nothing to resume) is refused, so is an answer to a request that is not the pending one, which leaves the operation pending; the right answer then goes on"

	| op error |
	self requireBackend.
	op := self operationFor: [ :i | i ].
	error := [ self prims primCallbackResume: op answer: 1 ] on: CallbackKitError do: [ :e | e ].
	self assert: error class equals: CallbackKitError.
	self assert: (error messageText includesSubstring: 'no request').
	op := self operationFor: [ :i | i ].
	self assert: (self prims primCallN: 3 tag: 1 op: op) identicalTo: op.
	op instVarNamed: #answerSeq put: op requestSeq - 1.
	error := [ self prims primCallbackResume: op answer: 1 ] on: CallbackKitError do: [ :e | e ].
	self assert: error class equals: CallbackKitError.
	self deny: op isLive.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testRunResumesWithTheLighterPrimitive [
	"run: sends the operation's own primitive once, to start the call, and the kit's primCallbackResume:answer: after each block (SPEC 4.6)"

	| prims op |
	self requireBackend.
	prims := CallbackKitTestCountingPrimitives.
	prims reset.
	op := operations add: (prims operationFor: [ :i | i * 3 ]).
	self assert: (op run: [ prims primCallN: 100 tag: 1 op: op ]) equals: 15150.
	self assert: prims callNSends equals: 1.
	self assert: prims resumeSends equals: 100.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testCloseFromAnotherProcess [
	"The caller held in a block (as by a debugger) while another process closes its operation (as sqlite.st's closeAll at quit): CallbackKitAborted when the caller goes on"

	| op process outcome done |
	self requireBackend.
	done := Semaphore new.
	op := self operationFor: [ :i |
		      i = 4 ifTrue: [ Processor activeProcess suspend ].
		      i ].
	process := [
	           outcome := [ op run: [ self prims primCallN: 10 tag: 1 op: op ] ]
		                      on: CallbackKitError
		                      do: [ :e | e class ].
	           done signal ] forkAt: Processor activePriority + 1.
	self assert: process isSuspended.
	self assert: op isLive.
	self assert: op close isInteger.
	self assertNoLiveOperation.
	process resume.
	self deny: (done waitTimeoutMilliseconds: 5000).
	self assert: outcome equals: CallbackKitAborted.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testCloseFromTheBlock [

	| op error closed |
	self requireBackend.
	op := self operationFor: [ :i |
		      i = 3 ifTrue: [ closed := op close ].
		      i ].
	error := [ op run: [ self prims primCallN: 10 tag: 1 op: op ] ]
		         on: CallbackKitError
		         do: [ :e | e ].
	self assert: error class equals: CallbackKitAborted.
	self assert: closed isInteger.
	self assert: op isClosed.
	self assert: op close isNil.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testDepth [
	"200 KiB of the 256 KiB stack of an operation, the block called at the bottom"

	| result |
	self requireBackend.
	result := self prims depth: 200 * 1024 do: [ :bytes |
		          Array new: 1000.
		          bytes ].
	self assert: result first equals: 200 * 1024.
	self assert: (result at: 2) >= (200 * 1024).
	self assert: (result at: 2) <= (result at: 3).
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testErrorInTheBlockReachesTheCaller [
	"An error the block does not handle reaches the caller's handler unchanged, with the block and the operation on its stack; the unwind closes the operation"

	| op error methods |
	self requireBackend.
	op := self operationFor: [ :i |
		      i = 5 ifTrue: [ 1 / 0 ].
		      i ].
	error := [ op run: [ self prims primCallN: 10 tag: 1 op: op ] ]
		         on: ZeroDivide
		         do: [ :e |
			         methods := self methodsAbove: e signalerContext.
			         e ].
	self assert: error class equals: ZeroDivide.
	self assert: (methods includes: CallbackKitOperation >> #answerPendingRequest).
	self assert: (methods includes: CallbackKitOperation >> #run:).
	self assert: (methods includes: CallbackKitTest >> #testErrorInTheBlockReachesTheCaller).
	self deny: op isLive.
	self assert: op isClosed.
	self assertNoLiveOperation.
	"the operation runs again, afresh"
	self assert: (self prims callN: 10 do: [ :i | i ]) equals: 55
]

{ #category : 'tests' }
CallbackKitTest >> testEveryKindOfValue [
	"The library's values of every kind, made on the operation's stack, as the block sees them"

	| args result |
	self requireBackend.
	result := self prims
		          callArgs: 0
		          accept: 1 << 2
		          do: (CallbackKitTestWholeArguments new block: [ :values |
				           args := values.
				           7 ]).
	self assert: result equals: #( 2 7 ).
	self assert: args size equals: 29.
	self assert: (args first: 4) equals: { nil. true. false. 42 }.
	self assert: (args at: 5) equals: (2 raisedTo: 63) - 1.
	self assert: (args at: 6) equals: (2 raisedTo: 63) negated.
	self assert: (args at: 7) class equals: SmallInteger.
	self assert: (args at: 8) class equals: LargePositiveInteger.
	self assert: (args at: 9) equals: 1.5.
	self assert: (args at: 10) isNaN.
	self assert: (args at: 13) signBit equals: 1.
	self assert: (args at: 15) class equals: BoxedFloat64.
	self assert: (args at: 16) class equals: WideString.
	self assert: (args at: 17) equals: 'ascii'.
	self assert: (args at: 26) equals: #[ 0 1 255 ].
	self assert: (args at: 28) equals: { 0. -1. (2 raisedTo: 63) - 1. (2 raisedTo: 63) negated. (2 raisedTo: 60) - 1. (2 raisedTo: 60) negated. 2 raisedTo: 60 }.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testForwardedDestination [
	"A destination replaced by becomeForward: in a block: the plugin follows it and goes on"

	| values result |
	self requireBackend.
	values := Array new: 1000.
	result := self prims sink: 1000 into: values every: 100 bigBytes: 0 do: [ :i :bytes |
		          i = 500 ifTrue: [ values becomeForward: values copy ].
		          i ].
	self assert: result equals: 1000.
	self assert: (values allSatisfy: [ :each | each notNil ]).
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testInfo [

	| info |
	self requireBackend.
	self assert: (CallbackKit backendFor: self prims) equals: #coroutine.
	info := CallbackKit infoFor: self prims.
	self assert: (info at: #backend) equals: #coroutine.
	self assert: (info at: #maxLive) equals: 64.
	self assert: (info at: #layoutVersion) equals: CallbackKitOperation layoutVersion.
	self assert: (info at: #stacks) size equals: 7.
	self assert: ((info at: #stacks) allSatisfy: [ :each | each value = (256 * 1024) ]).
	self assert: ((info at: #switch) isString and: [ (info at: #switch) notEmpty ]).
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testLayout [
	"The slots the plugins read by index (pharo-vm, cbkGlue.h)"

	self
		assert: (CallbackKitOperation allInstVarNames first: 11)
		equals: #( #id #primitives #buffers #requestTag #requestArgs #requestSeq #answer #answerSeq #wideProto #registry #session ).
	self assert: CallbackKitOperation new wideProto class equals: WideString.
	self assert: CallbackKitOperation new id equals: 0
]

{ #category : 'tests' }
CallbackKitTest >> testManyCallsWithScavenges [
	"300,000 calls, each block allocating, with scavenges between the calls"

	| scavenges n |
	self requireBackend.
	n := 300000.
	scavenges := Smalltalk vm parameterAt: 9.
	self assert: (self prims callN: n do: [ :i | (Array new: 100) size + i - 100 ]) equals: n * (n + 1) / 2.
	self assert: (Smalltalk vm parameterAt: 9) - scavenges > 10.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testMutexInTheBlock [
	"The block runs in the caller: a Mutex the caller holds is re-entrant there"

	| mutex |
	self requireBackend.
	mutex := Mutex new.
	self assert: (mutex critical: [ self prims callN: 10 do: [ :i | mutex critical: [ i ] ] ]) equals: 55.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testNesting [
	"2^12 calls at 12 levels: each block of the 11 upper levels starts another operation of the same plugin; at most 12 live"

	| leaves maxLive nest |
	self requireBackend.
	leaves := maxLive := 0.
	nest := nil.
	nest := [ :depth :j |
	        maxLive := maxLive max: self live.
	        depth = 0
		        ifTrue: [
			        leaves := leaves + 1.
			        1 ]
		        ifFalse: [ self prims nest: depth - 1 fanout: 2 do: nest ] ].
	self assert: (self prims nest: 11 fanout: 2 do: nest) equals: 4096.
	self assert: leaves equals: 4096.
	self assert: maxLive equals: 12.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testNonLocalReturn [

	self requireBackend.
	#( 1 3 10 ) do: [ :k | self assert: (self returnAt: k) equals: #returned ].
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testProceedReturnsIntoTheBlock [
	"An error resumed by the caller's handler (what the debugger's Proceed does) returns into the block, which goes on; so does a resumed Warning"

	| result |
	self requireBackend.
	result := [
	          self prims callN: 10 do: [ :i |
		          i = 5
			          ifTrue: [ (Error new signal: 'proceed') + 100 ]
			          ifFalse: [ i ] ] ]
		          on: Error
		          do: [ :e | e resumeUnchecked: 5 ].
	self assert: result equals: 155.
	result := [ self prims callN: 3 do: [ :i | (Warning signal: 'w') ifNil: [ i ] ifNotNil: [ :x | x ] ] ]
		          on: Warning
		          do: [ :e | e resume: nil ].
	self assert: result equals: 6.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testProcessInTheBlock [
	"The block runs in the caller's process"

	| caller seen |
	self requireBackend.
	caller := Processor activeProcess.
	seen := IdentitySet new.
	self prims callN: 5 do: [ :i |
		seen add: Processor activeProcess.
		i ].
	self assert: seen asArray equals: { caller }.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testRefusedCloseKeepsTheOperationLive [
	"A close the plugin refuses (an operation nested in this one on the same library handle is live) signals CallbackKitError and leaves the operation live: its run: and its later close still work"

	| op |
	op := CallbackKitOperation primitives: CallbackKitTestRefusingPrimitives registry: CallbackKitRegistry new.
	op instVarNamed: #id put: 12345.
	self assert: op isLive.
	self should: [ op close ] raise: CallbackKitError.
	self assert: op isLive.
	self deny: op isClosed.
	op primitives: CallbackKitTestMissingPrimitives.
	self assert: op close isNil.
	self assert: op isClosed.
	self deny: op isLive
]

{ #category : 'tests' }
CallbackKitTest >> testRestartOfAnswerPendingRequest [
	"The Restart of the debugger on answerPendingRequest (the sender of the block's context) evaluates the block again for the request the library waits for: the result is right, and the library got one answer per request"

	| frame process done result evaluations before |
	self requireBackend.
	#( 1 5 10 ) do: [ :stop |
		evaluations := 0.
		frame := nil.
		done := Semaphore new.
		before := self callbacks.
		process := [
		           result := self prims callN: 10 do: [ :i |
			                     evaluations := evaluations + 1.
			                     (evaluations = stop and: [ frame isNil ]) ifTrue: [
				                     frame := thisContext sender.
				                     Processor activeProcess suspend ].
			                     i ].
		           done signal ] forkAt: Processor activePriority + 1.
		self assert: process isSuspended.
		self assert: frame method identicalTo: CallbackKitOperation >> #answerPendingRequest.
		process popTo: frame.
		process restartTop.
		process resume.
		self deny: (done waitTimeoutMilliseconds: 5000).
		self assert: result equals: 55.
		self assert: evaluations equals: 11.
		self assert: self callbacks - before equals: 10.
		self assertNoLiveOperation ]
]

{ #category : 'tests' }
CallbackKitTest >> testRestartOfRun [
	"The Restart of the debugger on run: unwinds the frames above it, which closes the operation (its library call aborted), and run: starts a new library call: the result is right"

	| frame process done result evaluations |
	self requireBackend.
	#( 1 5 10 ) do: [ :stop |
		evaluations := 0.
		frame := nil.
		done := Semaphore new.
		process := [
		           result := self prims callN: 10 do: [ :i |
			                     evaluations := evaluations + 1.
			                     (evaluations = stop and: [ frame isNil ]) ifTrue: [
				                     frame := self contextOf: CallbackKitOperation >> #run: above: thisContext.
				                     Processor activeProcess suspend ].
			                     i ].
		           done signal ] forkAt: Processor activePriority + 1.
		self assert: process isSuspended.
		self assert: frame notNil.
		self assert: self live equals: 1.
		process popTo: frame.
		self assertNoLiveOperation.
		process restartTop.
		process resume.
		self deny: (done waitTimeoutMilliseconds: 5000).
		self assert: result equals: 55.
		self assert: evaluations equals: stop + 10.
		self assertNoLiveOperation ]
]

{ #category : 'tests' }
CallbackKitTest >> testReuseAfterAnError [

	| op |
	self requireBackend.
	op := self operationFor: [ :i |
		      i = 2 ifTrue: [ Error signal: 'once' ].
		      i ].
	self should: [ op run: [ self prims primCallN: 3 tag: 1 op: op ] ] raise: Error.
	self assert: op isClosed.
	op registry removeAt: 1.
	op registry add: [ :i | i ].
	self assert: (op run: [ self prims primCallN: 3 tag: 1 op: op ]) equals: 6.
	self deny: op isClosed.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testRoomForLargeRequests [
	"Requests of 32 MiB each, kept by the block, more than the free old space holds: made after the image collected and grew old space"

	| n values kept oldBefore oldMost room result |
	self requireBackend.
	Smalltalk garbageCollect.
	n := (Smalltalk vm parameterAt: 54) // (32 * 1024 * 1024) + 3.
	values := Array new: n * 10.
	oldBefore := Smalltalk vm parameterAt: 1.
	oldMost := oldBefore.
	room := CallbackKitOperation roomMade.
	kept := OrderedCollection new.
	result := self prims sink: n * 10 into: values every: 10 bigBytes: 32 * 1024 * 1024 do: [ :i :bytes |
		          kept add: bytes.
		          oldMost := oldMost max: (Smalltalk vm parameterAt: 1).
		          self assert: bytes size equals: 32 * 1024 * 1024.
		          i ].
	kept := nil.
	Smalltalk garbageCollect.
	self assert: result equals: n * 10.
	self assert: CallbackKitOperation roomMade > room.
	self assert: oldMost > (oldBefore + (32 * 1024 * 1024)).
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testRoomNotFoundThreeTimesSignalsOutOfMemory [
	"A primitive that answers the operation fresh with the bytes to make room for (no room in object memory), again and again: run: makes room twice (the second time growing memory by twice the bytes whatever the collection freed), then signals OutOfMemory instead of looping"

	| op sends room |
	op := CallbackKitOperation primitives: CallbackKitTestMissingPrimitives registry: CallbackKitRegistry new.
	sends := 0.
	room := CallbackKitOperation roomMade.
	self
		should: [
			op run: [
				sends := sends + 1.
				op instVarNamed: #requestArgs put: 4096.
				op ] ]
		raise: OutOfMemory.
	self assert: sends equals: 3.
	self assert: CallbackKitOperation roomMade - room equals: 3.
	self deny: op isLive
]

{ #category : 'tests' }
CallbackKitTest >> testRunTwiceIsRefused [
	"One operation per primitive call: run: of an operation that runs signals CallbackKitError"

	| op error |
	self requireBackend.
	op := self operationFor: [ :i | op run: [ self prims primCallN: 1 tag: 1 op: op ] ].
	error := [ op run: [ self prims primCallN: 3 tag: 1 op: op ] ]
		         on: CallbackKitError
		         do: [ :e | e ].
	self assert: error class equals: CallbackKitError.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testCloseOfAClosedOperationSendsNothing [
	"A closed operation keeps its dead id. Closing it again answers nil without asking the plugin, even when a live operation has got the same id (the generation of the plugin's ids wraps after 2 raisedTo: 26 opens, agy u6 A11.2; simulated here by giving the closed operation the live one's id): the live one is not aborted"

	| opA opB result |
	self requireBackend.
	opA := self operationFor: [ :i | 1 / 0 ].
	self should: [ opA run: [ self prims primCallN: 3 tag: 1 op: opA ] ] raise: ZeroDivide.
	self assert: opA isClosed.
	opB := self operationFor: [ :i |
		       i = 2 ifTrue: [
			       opA instVarNamed: #id put: opB id.
			       self assert: opA close isNil.
			       self assert: opB isLive ].
		       i ].
	result := opB run: [ self prims primCallN: 3 tag: 1 op: opB ].
	self assert: result equals: 6.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testChangedDestinationsAreRefused [
	"buffers answers a copy of the destinations: storing into it changes nothing. Destinations changed in the operation itself while a block runs (a read-only Array, one too small, reached here with instVarNamed:) are refused at the resend (CallbackKitError, #'bad argument'), nothing is written into them, and the operation is closed"

	| op values copy error readOnly |
	self requireBackend.
	values := Array new: 10.
	op := self operationFor: [ :i :bytes |
		      copy := op buffers.
		      copy at: 1 put: ((Array new: 10) beReadOnlyObject; yourself).
		      i ].
	self assert: (op run: [ self prims primSink: 10 into: values tag: 1 every: 5 bigBytes: 0 op: op ]) equals: 10.
	self deny: copy identicalTo: (op instVarNamed: #buffers).
	self assert: (values at: 8) equals: { 8 }.
	#( #readOnly #small #bytes ) do: [ :mode |
		values := Array new: 10.
		readOnly := (Array new: 10) beReadOnlyObject; yourself.
		op := self operationFor: [ :i :bytes |
			      | buffers |
			      buffers := op instVarNamed: #buffers.
			      mode = #readOnly ifTrue: [ buffers at: 1 put: readOnly ].
			      mode = #small ifTrue: [ buffers at: 1 put: (Array new: 2) ].
			      mode = #bytes ifTrue: [ buffers at: 1 put: (ByteArray new: 80) ].
			      i ].
		error := [ op run: [ self prims primSink: 10 into: values tag: 1 every: 5 bigBytes: 0 op: op ] ]
			         on: CallbackKitError
			         do: [ :e | e ].
		self assert: error class equals: CallbackKitError.
		self assert: (error messageText includesSubstring: 'changed').
		self assert: (values at: 6) isNil.
		self assert: (readOnly allSatisfy: [ :each | each isNil ]).
		self deny: op isLive ].
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testSinkOnTheOperationStack [
	"Objects made by the plugin on the operation's stack, into a tenured destination, with scavenges in the blocks between them"

	| n values result scavenges |
	self requireBackend.
	n := 20000.
	values := Array new: n.
	Smalltalk garbageCollect.
	scavenges := Smalltalk vm parameterAt: 9.
	result := self prims sink: n into: values every: 100 bigBytes: 0 do: [ :i :bytes |
		          1 to: 20 do: [ :k | Array new: 2000 ].
		          i ].
	self assert: result equals: n.
	self assert: (Smalltalk vm parameterAt: 9) - scavenges > 2.
	Smalltalk garbageCollectMost.
	1 to: n do: [ :i |
		| each |
		each := values at: i.
		i \\ 4 = 1 ifTrue: [ self assert: each equals: (2 raisedTo: 62) + i ].
		i \\ 4 = 2 ifTrue: [ self assert: each equals: i asFloat * 1.0e-300 ].
		i \\ 4 = 3 ifTrue: [ self assert: each equals: 's' , i printString ].
		i \\ 4 = 0 ifTrue: [ self assert: each equals: { i } ] ].
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testStaleAfterARestart [
	"A new session of the operations started inside a block (what CallbackKit class>>#startUp: does when the image starts again after a save in a block): CallbackKitStale when the block returns, and the stale operation's id is never sent"

	| op error before |
	self requireBackend.
	before := self callbacks.
	op := self operationFor: [ :i |
		      i = 3 ifTrue: [ CallbackKit startUp: true ].
		      i ].
	error := [ op run: [ self prims primCallN: 10 tag: 1 op: op ] ]
		         on: CallbackKitError
		         do: [ :e | e ].
	self assert: error class equals: CallbackKitStale.
	self assert: error isFromEarlierSession.
	self assert: error operation identicalTo: op.
	self assert: op isStale.
	self deny: op isLive.
	self assert: op close isNil.
	"the plugin did not get the third answer; in a real restart its operation is gone, here close it"
	self assert: self callbacks - before equals: 2.
	self assert: self live equals: 1.
	self assert: (self prims primCallbackClose: op) isInteger.
	self assertNoLiveOperation.
	"the operation starts afresh in the new session (two calls: its block would start another session at the third)"
	self assert: (op run: [ self prims primCallN: 2 tag: 1 op: op ]) equals: 3.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testTerminateAtAnyMoment [
	"Callers terminated by another process at any moment: no operation stays live"

	self requireBackend.
	200 timesRepeat: [
		| process |
		process := [ [ self prims callN: 100 do: [ :i | i ] ] repeat ] forkAt: Processor userBackgroundPriority.
		(Delay forMilliseconds: 1) wait.
		process terminate ].
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testTerminateInTheBlock [
	"terminate of a caller waiting in a block unwinds it (its ensure: blocks run) and closes the operation"

	| process op ensured inBlock |
	self requireBackend.
	inBlock := Semaphore new.
	ensured := false.
	op := self operationFor: [ :i |
		      i = 5 ifTrue: [
			      inBlock signal.
			      Semaphore new wait ].
		      i ].
	process := [ [ op run: [ self prims primCallN: 10 tag: 1 op: op ] ] ensure: [ ensured := true ] ] forkAt: Processor activePriority + 1.
	self deny: (inBlock waitTimeoutMilliseconds: 5000).
	self assert: op isLive.
	self assert: self live equals: 1.
	process terminate.
	self assert: process isTerminated.
	self assert: ensured.
	self assert: op isClosed.
	self deny: op isLive.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testTooDeep [
	"64 live operations of the plugin, nested; the 65th signals CallbackKitTooDeep, whose unwind closes the 64"

	| deep maxLive error |
	self requireBackend.
	maxLive := 0.
	deep := nil.
	deep := [ :i |
	        maxLive := maxLive max: self live.
	        self prims callN: 1 do: deep ].
	error := [ self prims callN: 1 do: deep ]
		         on: CallbackKitError
		         do: [ :e | e ].
	self assert: error class equals: CallbackKitTooDeep.
	self assert: maxLive equals: 64.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testTwoProcesses [
	"Two callers interleaved, call by call"

	| done results |
	self requireBackend.
	done := Semaphore new.
	results := Array new: 2.
	1 to: 2 do: [ :k |
		[
		results at: k put: (self prims callN: 1000 do: [ :i |
				 Processor yield.
				 i * k ]).
		done signal ] forkAt: Processor activePriority - 1 ].
	2 timesRepeat: [ self deny: (done waitTimeoutSeconds: 60) ].
	self assert: results equals: #( 500500 1001000 ).
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testUnavailable [
	"Without a backend (WebAssembly) the plugin refuses every operation: CallbackKitUnavailable"

	(CallbackKit isAvailableFor: self prims) ifTrue: [ self skip: 'the CallbackKitTestPlugin has a backend on this VM' ].
	self assert: (CallbackKit backendFor: self prims) equals: #none.
	self should: [ CallbackKit checkAvailableFor: self prims ] raise: CallbackKitUnavailable.
	self should: [ self prims callN: 3 do: [ :i | i ] ] raise: CallbackKitUnavailable.
	self assert: self live equals: 0
]

{ #category : 'tests' }
CallbackKitTest >> testUnavailableWithoutThePlugin [

	| missing |
	missing := CallbackKitTestMissingPrimitives.
	self assert: (CallbackKit backendFor: missing) equals: #none.
	self deny: (CallbackKit isAvailableFor: missing).
	self assert: (CallbackKit infoFor: missing) isNil.
	self assert: (CallbackKit liveOperationsFor: missing) equals: 0.
	self should: [ CallbackKit checkAvailableFor: missing ] raise: CallbackKitUnavailable.
	self should: [ missing callN: 3 do: [ :i | i ] ] raise: CallbackKitUnavailable
]

{ #category : 'tests' }
CallbackKitTest >> testWrongThread [
	"A library call back from another thread is refused, the operation untouched: the plugin reports it, CallbackKitWrongThread"

	| op error |
	self requireBackend.
	op := self operationFor: [ :x | x ].
	self assert: (op run: [ self prims primWrongThread: 1 op: op ]) equals: #( 3 2 ).
	error := [ self prims wrongThreadDo: [ :x | x ] ]
		         on: CallbackKitError
		         do: [ :e | e ].
	self assert: error class equals: CallbackKitWrongThread.
	self assertNoLiveOperation
]

{ #category : 'tests' }
CallbackKitTest >> testRunDoesNotRunTwiceAnOperationFinishedElsewhere [
	"A resume sent by hand from a block (or from another process) that finishes the operation leaves it fresh: run: signals CallbackKitError instead of sending its primitive again, which would run the library call twice (agy's review of workflow 5, cbkit A6)"

	| op calls error |
	self requireBackend.
	calls := 0.
	op := self operationFor: [ :i |
		      (calls := calls + 1) > 3 ifTrue: [ self error: 'the library call ran again' ].
		      op instVarNamed: #answerSeq put: op requestSeq.
		      self prims primCallbackResume: op answer: 7.
		      i ].
	error := [ op run: [ self prims primCallN: 1 tag: 1 op: op ] ] on: CallbackKitError do: [ :e | e ].
	self assert: (error isKindOf: CallbackKitError).
	self assert: (error messageText includesSubstring: 'finished by another sender').
	self assert: calls equals: 1.
	self assertNoLiveOperation
]
