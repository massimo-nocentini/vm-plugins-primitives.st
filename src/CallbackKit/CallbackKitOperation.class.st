"
I am one operation of the callback kit (pharo-vm, `plugins/CallbackKit`, `docs/CallbackKit.md`): a library call that a primitive runs on a C stack of its own, and that may call back into the image (a SQL function, a collation, a regex callout) before it returns.

A callback-capable primitive takes me as its last argument. While a request of the library waits for its answer, the primitive answers me (not a result): `run:` then evaluates the request's block in the calling process, with the request's values, and sends my plugin's `primCallbackResume:answer:` (the kit's lighter resume: two arguments, the destinations of the batch being kept in me), which gives the answer to the library and runs it on until its next request or its end, and then answers as the primitive would have:

	op := CallbackKitOperation primitives: MyPluginPrimitives registry: (CallbackKitRegistry with: [ :x | x * 2 ]).
	op run: [ MyPluginPrimitives primDoSomething: 42 op: op ]

The block runs in the caller, between two sends of the primitive: its exception handlers, its debugger (with the real stack), its Mutexes (re-entrant for their owner), its process variables and its `terminate` are the caller's, as in a `collect:`. An exception the block does not handle reaches the caller unchanged; when the caller unwinds (an error handled outside, a non-local return, `terminate`), `run:` closes me: the library sees abort answers and its result is discarded. A block may start another operation (nested), of the same plugin too, up to 64 live operations per plugin (`CallbackKitTooDeep` beyond).

My slots are read and written by the plugins by index, in this order (layout version 1, `layoutVersion`; the plugin checks that I have at least 11 slots):
- `id`: 0 when I am fresh, else the id of my operation in the plugin (a packed SmallInteger; it stays after a close, and names no live operation then);
- `primitives`: the class whose class side has my plugin's primitives, among them `primCallbackClose:`, `primCallbackInfo` and `primCallbackResume:answer:` (the kit's three: the last gives a block's answer to the library without the resend of the operation's own primitive, and fails as that primitive would);
- `buffers`: the destinations of my batch, kept by the plugin (the same objects from one send to the next);
- `requestTag`, `requestArgs`, `requestSeq`: the pending request: the index of its block in `registry`, its values (an Array), and its number;
- `answer`, `answerSeq`: the block's answer and the number of the request it answers; the plugin refuses an answer whose number is not the pending request's, so restarting a frame in the debugger answers the right request;
- `wideProto`: an empty instance of the class of wide text (`WideString new`), or nil (then the plugin passes wide text as a ByteArray);
- `registry`: the blocks (a `CallbackKitRegistry`);
- `session`: the session of the operations I was started in (see `CallbackKit`).
Then my own slot, which no plugin reads: `closed`, true once `close` was sent while I had an id.

A request whose objects could not be made on the operation's stack (no room in object memory: the plugin never collects nor grows memory there) arrives with `requestArgs` the number of bytes it needs and `requestSeq` unchanged; `run:` then collects garbage, grows memory when that freed too little (as `Behavior>>#handleFailingBasicNew:` does), and sends the primitive again, which makes the request. The same answer, with my id 0 (fresh again), comes when the objects of the primitive's own result could not be made (a row of SQLite): the resend runs the library call afresh. The plugins never fail with `#'insufficient object memory'` there: the VM's own retry of that failure is not safe for them. When the resend finds no room again, `run:` grows memory by twice the bytes, and the third time in a row it signals `OutOfMemory`.

I am reusable: once my primitive returned I am fresh again (id 0), and a `run:` that starts on an operation that was closed (by an unwind of `run:`, the Restart of `run:` in the debugger among them) starts a new library call. That call starts from the state the close left in the library: a call that continues an earlier one may refuse to start over (sqlite.st: the Restart of the `run:` of a cursor's later batch signals `SQLiteMisuse`, its statement having been reset by the close; the first batch runs again from its first row). The Restart of `answerPendingRequest` in the debugger evaluates the block again for the same request.

A failure of my plugin's primitive that concerns me is signalled by `failed:` (the primitives send it): `CallbackKitBadAnswer`, `CallbackKitTooDeep`, `CallbackKitAborted`, `CallbackKitStale`, `CallbackKitUnavailable`, or `CallbackKitError`; I am closed first.
"
Class {
	#name : 'CallbackKitOperation',
	#superclass : 'Object',
	#instVars : [
		'id',
		'primitives',
		'buffers',
		'requestTag',
		'requestArgs',
		'requestSeq',
		'answer',
		'answerSeq',
		'wideProto',
		'registry',
		'session',
		'closed'
	],
	#classVars : [
		'CurrentSession',
		'RoomMade'
	],
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'sessions' }
CallbackKitOperation class >> currentSession [
	"The token of this session of the operations: every operation started in it holds it"

	^ CurrentSession ifNil: [ CurrentSession := Object new ]
]

{ #category : 'class initialization' }
CallbackKitOperation class >> initialize [

	CurrentSession ifNil: [ CurrentSession := Object new ].
	RoomMade ifNil: [ RoomMade := 0 ]
]

{ #category : 'accessing' }
CallbackKitOperation class >> layoutVersion [
	"The version of my slot layout, which primCallbackInfo reports (pharo-vm, CBK_OP_LAYOUT_VERSION)"

	^ 1
]

{ #category : 'sessions' }
CallbackKitOperation class >> newSession [
	"Start a new session of the operations (CallbackKit class>>#startUp: at a resuming start): the operations of the earlier one are stale: run: signals CallbackKitStale after their pending block, and a primitive sent with one of their ids anyway finds no operation (the plugin's ids carry a nonce drawn at each start) and signals it too"

	CurrentSession := Object new
]

{ #category : 'instance creation' }
CallbackKitOperation class >> primitives: aPrimitivesClass registry: aRegistry [
	"A fresh operation of the plugin whose primitives aPrimitivesClass has, whose requests name the blocks of aRegistry"

	^ self new
		  primitives: aPrimitivesClass;
		  registry: aRegistry;
		  yourself
]

{ #category : 'statistics' }
CallbackKitOperation class >> roomMade [
	"How many times run: collected garbage (or grew memory) for a request that had no room"

	^ RoomMade ifNil: [ 0 ]
]

{ #category : 'accessing' }
CallbackKitOperation >> answer [

	^ answer
]

{ #category : 'accessing' }
CallbackKitOperation >> answerSeq [

	^ answerSeq
]

{ #category : 'running' }
CallbackKitOperation >> answerPendingRequest [
	"Evaluate the block of the pending request in this process, with the request's values, and keep its answer for the next send. Restarting this frame in the debugger evaluates the block again for the same request"

	answer := (registry at: requestTag) valueWithArguments: requestArgs.
	answerSeq := requestSeq.
	session == CurrentSession ifFalse: [ self signalStale ]
]

{ #category : 'accessing' }
CallbackKitOperation >> buffers [
	"A copy of the destinations of my batch (nil when there are none): the plugin keeps the objects of the first send in my slot and writes the rows into them after every block; a block cannot replace them (the plugin also checks them again at every resend, and refuses changed ones with #'bad argument')"

	^ buffers copy
]

{ #category : 'running' }
CallbackKitOperation >> close [
	"Abort my library call if it is live: the plugin resumes it with abort answers until it returns, and frees its stack. Answer the result of the library call (an Integer), or nil when I had no live operation (idempotent). A later send of the primitive with me signals CallbackKitAborted; a later run: starts afresh.
	A plugin may refuse the close (CallbackKitError, and I stay live): an operation of the same library handle started inside one of my blocks is still live, and must end first (SQLite: a statement of my connection run by one of my blocks), as an unwinding process ends them anyway, innermost first"

	| result |
	"(a closed operation keeps its dead id: never sent again, it could name a live operation once the plugin's ids wrap)"
	(id = 0 or: [ closed ]) ifTrue: [ ^ nil ].
	session == CurrentSession ifFalse: [
		closed := true.
		^ nil ].
	result := primitives primCallbackClose: self.
	closed := true.
	^ result
]

{ #category : 'failures' }
CallbackKitOperation >> errorFor: errorCode [
	"The error of a failure of a primitive sent with me"

	errorCode == #'callback error' ifTrue: [
		^ CallbackKitBadAnswer new
			  answer: answer;
			  yourself ].
	errorCode == #'resource limit exceeded' ifTrue: [ ^ CallbackKitTooDeep new ].
	errorCode == #'unsupported operation' ifTrue: [ ^ CallbackKitUnavailable new ].
	errorCode == #'not found' ifTrue: [
		id = 0 ifTrue: [ ^ CallbackKitUnavailable new messageText: 'the VM has not got the plugin of ' , primitives name ].
		session == CurrentSession ifFalse: [ ^ CallbackKitStale new ].
		^ CallbackKitAborted new ].
	errorCode == #'inappropriate operation' ifTrue: [
		^ CallbackKitError new messageText:
			  'the operation does not belong to this primitive or library handle, or no request of it waits for this answer' ].
	errorCode == #'bad argument' ifTrue: [
		^ CallbackKitError new messageText: (id = 0
				   ifTrue: [ 'not a CallbackKitOperation, or a bad wideProto' ]
				   ifFalse: [ 'the destinations of the batch or the wideProto were changed while a block ran' ]) ].
	^ CallbackKitError new messageText: 'the primitive failed: ' , errorCode printString
]

{ #category : 'failures' }
CallbackKitOperation >> failed: errorCode [
	"Signal the error of a failure (errorCode, the primitive's error code) of a primitive sent with me, after closing me. The Smalltalk sides of the plugins send it for the failures they do not map themselves"

	| error |
	error := self errorFor: errorCode.
	error operation: self.
	self close.
	^ error signal
]

{ #category : 'testing' }
CallbackKitOperation >> hasUnansweredRequest [
	"True when a request waits for the block's answer"

	^ requestSeq ~= answerSeq
]

{ #category : 'accessing' }
CallbackKitOperation >> id [

	^ id
]

{ #category : 'initialization' }
CallbackKitOperation >> initialize [

	super initialize.
	id := requestSeq := answerSeq := 0.
	wideProto := WideString new.
	session := CurrentSession.
	closed := false
]

{ #category : 'testing' }
CallbackKitOperation >> isClosed [
	"True when close was sent while I had an operation (until a run: starts a new one)"

	^ closed
]

{ #category : 'testing' }
CallbackKitOperation >> isLive [
	"True while my plugin may hold an operation for me: started in this session, not finished and not closed"

	^ id ~= 0 and: [ closed not and: [ session == CurrentSession ] ]
]

{ #category : 'testing' }
CallbackKitOperation >> isStale [
	"True when I was started in an earlier session of the image and did not finish in it"

	^ id ~= 0 and: [ session ~~ CurrentSession ]
]

{ #category : 'running' }
CallbackKitOperation >> makeRoom [
	"The primitive answered me without a request to evaluate: what it has to make (a request, or the objects of its result) needs requestArgs bytes that object memory could not give. Collect garbage and grow memory when that freed too little, so that the next send makes it"

	self makeRoom: 1
]

{ #category : 'running' }
CallbackKitOperation >> makeRoom: attempt [
	"makeRoom for the attempt-th time in a row (no request answered in between): the first collects and grows memory when that freed too little (as Behavior>>#handleFailingBasicNew: does), the second collects and grows by twice requestArgs whatever was freed (the bytes may be spread over free chunks too small), the third signals OutOfMemory"

	requestArgs isInteger ifFalse: [ ^ (CallbackKitError new operation: self) signal: 'the primitive answered the operation without a request' ].
	RoomMade := self class roomMade + 1.
	attempt >= 3 ifTrue: [ ^ OutOfMemory signal ].
	attempt = 1 ifTrue: [
		Smalltalk garbageCollect < requestArgs ifTrue: [ Smalltalk growMemoryByAtLeast: requestArgs ].
		^ self ].
	Smalltalk garbageCollect.
	Smalltalk growMemoryByAtLeast: requestArgs * 2
]

{ #category : 'running' }
CallbackKitOperation >> prepareRun [
	"run: starts on an operation that is not fresh: after a close (an unwind of run:, the Restart of run: in the debugger, a close from elsewhere) a new library call starts; an operation of an earlier session is stale; an operation that runs cannot run twice"

	closed ifTrue: [
		id := requestSeq := answerSeq := 0.
		requestArgs := answer := nil.
		closed := false.
		^ self ].
	session == CurrentSession ifFalse: [ ^ self signalStale ].
	^ (CallbackKitError new operation: self) signal: 'the operation runs already (one operation per primitive call)'
]

{ #category : 'accessing' }
CallbackKitOperation >> primitives [

	^ primitives
]

{ #category : 'accessing' }
CallbackKitOperation >> primitives: aPrimitivesClass [

	primitives := aPrimitivesClass
]

{ #category : 'printing' }
CallbackKitOperation >> printOn: aStream [

	super printOn: aStream.
	aStream nextPut: $(.
	id = 0
		ifTrue: [ aStream nextPutAll: 'fresh' ]
		ifFalse: [
			aStream nextPutAll: (self isStale
					 ifTrue: [ 'stale' ]
					 ifFalse: [
						 closed
							 ifTrue: [ 'closed' ]
							 ifFalse: [ 'live' ] ]) ].
	self hasUnansweredRequest ifTrue: [ aStream nextPutAll: ', request ' ; print: requestSeq ].
	aStream nextPut: $)
]

{ #category : 'accessing' }
CallbackKitOperation >> registry [

	^ registry
]

{ #category : 'accessing' }
CallbackKitOperation >> registry: aRegistry [

	registry := aRegistry
]

{ #category : 'accessing' }
CallbackKitOperation >> requestArgs [

	^ requestArgs
]

{ #category : 'accessing' }
CallbackKitOperation >> requestSeq [

	^ requestSeq
]

{ #category : 'accessing' }
CallbackKitOperation >> requestTag [

	^ requestTag
]

{ #category : 'running' }
CallbackKitOperation >> run: aSendBlock [
	"Answer the result of the callback-capable primitive that aSendBlock sends with me as its operation, once its library call returned. While a request is pending the primitive answers me: evaluate its block (in this process) and give its answer to the library with my plugin's primCallbackResume:answer: (the kit's lighter resume, which answers as the primitive would); aSendBlock is sent only to start the call (again when the plugin made me fresh for want of room). When this process unwinds before the end (an error handled outside, a non-local return, terminate), close me"

	| result rooms |
	id = 0 ifFalse: [ self prepareRun ].
	session := CurrentSession.
	rooms := 0.
	^ [
	  result := aSendBlock value.
	  [ result == self ] whileTrue: [
		  "a live operation goes on with the kit's lighter resume (the destinations are kept in buffers)"
		  result := requestSeq = answerSeq
			            ifTrue: [
				            self makeRoom: (rooms := rooms + 1).
				            "one made fresh again (no room for its result) starts afresh with its own primitive"
				            id = 0
					            ifTrue: [ aSendBlock value ]
					            ifFalse: [ primitives primCallbackResume: self answer: answer ] ]
			            ifFalse: [
				            rooms := 0.
				            self answerPendingRequest.
				            "the plugin never makes an operation fresh while its block runs: an id of 0 here is the work of another sender of the resume (by hand, or from another process), and the call must not run twice"
				            id = 0 ifTrue: [ ^ self signalFinishedElsewhere ].
				            primitives primCallbackResume: self answer: answer ] ].
	  answer := nil.
	  result ] ifCurtailed: [ self close ]
]

{ #category : 'accessing' }
CallbackKitOperation >> session [

	^ session
]

{ #category : 'failures' }
CallbackKitOperation >> signalFinishedElsewhere [
	"run: found me fresh after a block answered: my library call was finished by a resume that run: did not send, whose result run: does not have"

	^ (CallbackKitError new operation: self) signal:
		  'the operation was finished by another sender of the resume while its block ran: its result is not known here'
]

{ #category : 'failures' }
CallbackKitOperation >> signalStale [

	^ (CallbackKitStale new operation: self) signal
]

{ #category : 'accessing' }
CallbackKitOperation >> wideProto [

	^ wideProto
]

{ #category : 'accessing' }
CallbackKitOperation >> wideProto: anEmptyWideStringOrNil [
	"The class of the wide text the plugin makes (an empty instance of it), or nil: wide text as a ByteArray"

	wideProto := anEmptyWideStringOrNil
]
