"
I am one asynchronous job of the VM's pool (see `AsyncJobs`). An owner (the Smalltalk side of a plugin) makes me with `AsyncJobs newJobFor: anOwner`, submits me with `submitWith: [ :key | ... its submit primitive with key ... ]`, and collects my result from its C state when asked (`collectAsyncJob:`); `AsyncJobs probe:arg:` makes probe jobs.

- `wait` (also `value`): my result, once I finished; or signals `AsyncJobFailed` (`code`, text from my owner), `AsyncJobCancelled` or `AsyncJobStale`. Several processes may wait for me. A wait inside the dispatcher signals `AsyncJobError`; on WebAssembly a wait inside an FFI callback signals `VMWaitInCallback` (no step runs until the callback returns). A terminated waiter does not cancel me.
- `waitTimeout: milliseconds`: true when I finished in time; signals nothing (answers at once whether I finished where `wait` would signal `VMWaitInCallback`).
- `result`: as `wait`; the result is collected once (my owner's `collectAsyncJob:`, in the calling process), my C side is then discarded, and the answer kept.
- `cancel`: asks me to stop; I still report once (cancelled, or done or failed if I finished first).
- `state`: `#new` (not submitted), `#queued`, `#running` (asked to the VM), `#done`, `#failed`, `#cancelled` (delivered by the dispatcher), `#stale` (submitted in an earlier session). `isDone` is true once the dispatcher delivered my end (or I am stale).
- `progress`: the counter my steps store (live while I run; the last one once I am done; 0 once I failed or was cancelled, whose records carry a code instead).
- `whenDone: aBlock`: `aBlock cull: self`, in a new process at the priority of the process that sent it, once I finished (at once if I had); I am held until then.
- While a process waits for me (`wait`, `result`, `waitTimeout:`) I am held too, so that a forked process that waits, which nothing else references, is not collected with me before my end.
- `discard`: cancels me if I run, and frees my C side now; my waiters then get `AsyncJobCancelled`.

A job of an owner that collects, delivered done and then dropped without `result` or `discard`, is discarded when the image collects it (`AsyncJobFinalizer`, registered at the delivery).

`finishedValue` is the value of my record: the progress of a done job, the code of a failed one. `printOn:` never asks the VM.
"
Class {
	#name : 'AsyncJob',
	#superclass : 'Object',
	#instVars : [
		'key',
		'id',
		'owner',
		'session',
		'state',
		'value',
		'progress',
		'result',
		'collects',
		'collected',
		'collectLock',
		'discarded',
		'handlers',
		'waiters',
		'backstop'
	],
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}

{ #category : 'private' }
AsyncJob >> addWaiter: aSemaphore [
	"Register aSemaphore, which my end signals: true, or false when I finished. While a process waits on it, AsyncJobs holds me: the waiting process is reachable only through me (my waiters, then the Semaphore it waits on) and I only through it, and Jobs holds me weakly, so a process forked to wait, which nothing else references, would be collected with me at the next full garbage collection, its ensure: blocks never run. The waits make aSemaphore first and register it inside the block whose unwinding removes it (removeWaiter:), so that a waiter terminated at any point leaves nothing registered"

	^ AsyncJobs critical: [
		  self isFinishedState
			  ifTrue: [ false ]
			  ifFalse: [
				  AsyncJobs hold: self.
				  (waiters ifNil: [ waiters := OrderedCollection new ]) add: aSemaphore.
				  true ] ]
]

{ #category : 'private' }
AsyncJob >> beStale [
	"The image started again since I was submitted: the VM has no trace of me. Wake my waiters (they get AsyncJobStale) and run my whenDone: blocks; nothing changes when nothing of me was left in the VM (collected, failed, cancelled, or a probe discarded at its end)"

	| blocks semaphores |
	AsyncJobs critical: [
		(self isFinishedState and: [ state ~~ #done or: [ discarded ] ]) ifTrue: [ ^ self ].
		state := #stale.
		blocks := handlers.
		handlers := nil.
		semaphores := waiters.
		waiters := nil.
		AsyncJobs release: self ].
	self wake: semaphores run: blocks
]

{ #category : 'actions' }
AsyncJob >> cancel [
	"Ask me to stop: true when asked, false when I had finished. I still report once: cancelled, or done or failed if I finished first"

	(self isDone or: [ id isNil or: [ discarded ] ]) ifTrue: [ ^ false ].
	^ (AsyncJobsPrimitives primCancel: id) == true
]

{ #category : 'private' }
AsyncJob >> checkSession [
	"Mark me stale when the image started again since I was submitted"

	session == AsyncJobs session ifFalse: [ self beStale ]
]

{ #category : 'private' }
AsyncJob >> collectedResult [
	"My result, collected once from my owner, after which my C side is discarded (a job whose owner collects nothing from the C side was discarded at its end)"

	| lock |
	lock := AsyncJobs critical: [ collectLock ifNil: [ collectLock := Mutex new ] ].
	^ lock critical: [
		  collected ifFalse: [
			  (collects and: [ discarded ]) ifTrue: [
				  ^ AsyncJobError new
					    job: self;
					    signal: 'the job was discarded before its result was collected' ].
			  result := owner collectAsyncJob: self.
			  collected := true.
			  self discardFinished ].
		  result ]
]

{ #category : 'actions' }
AsyncJob >> discard [
	"Free my C side now, cancelled first if I have not finished (my waiters then get AsyncJobCancelled); I am forgotten by AsyncJobs"

	self checkSession.
	discarded ifTrue: [ ^ self ].
	AsyncJobs forget: self.
	discarded := true.
	self removeBackstop.
	(id notNil and: [ state ~~ #stale ]) ifTrue: [ AsyncJobsPrimitives primDiscard: id ].
	self isFinishedState ifFalse: [ self finishedWith: 4 value: 0 ]
]

{ #category : 'private' }
AsyncJob >> discardId: anId [
	"Free the C side of anId, my id, in my session (an id that the VM no longer knows is answered as not found)"

	session == AsyncJobs session ifFalse: [ ^ self ].
	[ AsyncJobsPrimitives primDiscard: anId ]
		on: AsyncJobError
		do: [ :error | error return: nil ]
]

{ #category : 'private' }
AsyncJob >> discardFinished [
	"Free my C side (I finished)"

	discarded ifTrue: [ ^ self ].
	discarded := true.
	self removeBackstop.
	(id notNil and: [ session == AsyncJobs session ]) ifTrue: [ AsyncJobsPrimitives primDiscard: id ]
]

{ #category : 'testing' }
AsyncJob >> discardsWhenFinished [
	"True when nothing is to be collected from my C side once I finished: my owner collects nothing, or I did not end done"

	^ collects not or: [ state ~~ #done ]
]

{ #category : 'accessing' }
AsyncJob >> finishedValue [
	"The value of my record: my progress when I am done, the plugin's failure code when I failed, 0 or the plugin's value when cancelled; nil before I finished"

	^ value
]

{ #category : 'private' }
AsyncJob >> endLocked: stateCode value: anInteger [
	"Store my end, once (the lock of AsyncJobs is held): answer the Semaphores of my waiters and my whenDone: blocks, to wake and run (wake:run:) once the lock is released, or nil when I had finished"

	| ending |
	self isFinishedState ifTrue: [ ^ nil ].
	state := #( #queued #running #done #failed #cancelled ) at: stateCode + 1 ifAbsent: [ #failed ].
	self isFinishedState ifFalse: [ state := #failed ].
	value := anInteger.
	state == #done ifTrue: [ progress := anInteger ].
	ending := Array with: waiters with: handlers.
	handlers := nil.
	waiters := nil.
	AsyncJobs release: self.
	^ ending
]

{ #category : 'private' }
AsyncJob >> finishedWith: stateCode value: anInteger [
	"A discard before I finished (my record goes through AsyncJobs class>>#finished:state:value:): store my end, wake my waiters and run my whenDone: blocks, once"

	(AsyncJobs critical: [ self endLocked: stateCode value: anInteger ]) ifNotNil: [ :ending |
		self wake: ending first run: ending last ]
]

{ #category : 'accessing' }
AsyncJob >> id [
	"The VM's id of the job, nil before the submit"

	^ id
]

{ #category : 'accessing' }
AsyncJob >> id: anInteger [
	"The owner's submit primitive answered anInteger (prefer submitWith:). My id is known before AsyncJobs is told (submitted:), so that a discard of a process that runs meanwhile frees it"

	id := anInteger.
	state == #new ifTrue: [ state := #queued ].
	AsyncJobs submitted: self
]

{ #category : 'testing' }
AsyncJob >> isDiscarded [

	^ discarded
]

{ #category : 'testing' }
AsyncJob >> isDone [
	"True once my end was delivered (done, failed, cancelled) or I am stale"

	self checkSession.
	^ self isFinishedState
]

{ #category : 'private' }
AsyncJob >> isFinishedState [

	^ state == #done or: [ state == #failed or: [ state == #cancelled or: [ state == #stale ] ] ]
]

{ #category : 'accessing' }
AsyncJob >> key [
	"The key of my records, chosen by AsyncJobs before the submit"

	^ key
]

{ #category : 'accessing' }
AsyncJob >> owner [

	^ owner
]

{ #category : 'printing' }
AsyncJob >> printOn: aStream [
	"Without asking the VM"

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: state;
		nextPutAll: ' key ';
		print: key;
		nextPut: $)
]

{ #category : 'accessing' }
AsyncJob >> progress [
	"The counter my steps store: asked to the VM while I run, the last one once I am done; 0 once I failed or was cancelled (the record of a failed or cancelled job carries its code, or 0, not its progress)"

	| buffer |
	(self isDone or: [ id isNil or: [ discarded ] ]) ifTrue: [ ^ progress ].
	buffer := Array new: 2.
	(AsyncJobsPrimitives primState: id into: buffer) ifNil: [ ^ progress ].
	^ buffer at: 2
]

{ #category : 'private' }
AsyncJob >> removeWaiter: aSemaphore [
	"A waiter left before my end (terminated, timed out), or was not registered (I had finished, or it was terminated before): forget its Semaphore; AsyncJobs stops holding me when no process waits for me and I have no whenDone: block"

	AsyncJobs critical: [
		waiters ifNotNil: [
			waiters remove: aSemaphore ifAbsent: [ nil ].
			(waiters isEmpty and: [ handlers isNil ]) ifTrue: [ AsyncJobs release: self ] ] ]
]

{ #category : 'accessing' }
AsyncJob >> result [
	"My result, once I finished (waiting until then): collected once from my owner. Signal AsyncJobFailed, AsyncJobCancelled or AsyncJobStale otherwise"

	self waitUntilDone.
	state == #done ifTrue: [ ^ self collectedResult ].
	state == #failed ifTrue: [
		^ AsyncJobFailed new
			  job: self;
			  code: value;
			  signal: (owner errorTextFor: value) ].
	state == #cancelled ifTrue: [
		^ AsyncJobCancelled new
			  job: self;
			  signal: 'the job was cancelled' ].
	^ AsyncJobStale new
		  job: self;
		  signal: 'the job was submitted in an earlier session of the image'
]

{ #category : 'private' }
AsyncJob >> registerBackstop [
	"I was delivered done and my C side keeps my result until it is collected: register the finalizer that discards it if the image collects me first (sent by AsyncJobs once my id and my end are both known)"

	(collects and: [ state == #done and: [ discarded not and: [ backstop isNil and: [ id notNil ] ] ] ]) ifFalse: [ ^ self ].
	backstop := AsyncJobFinalizer id: id session: session.
	FinalizationRegistry default add: self finalizer: backstop
]

{ #category : 'private' }
AsyncJob >> removeBackstop [
	"My C side was discarded: my finalizer has nothing left to do. It stays in the registry until I am collected (removing it cost 1.9 us a job, adding it 0.7 us), and then does nothing"

	backstop ifNil: [ ^ self ].
	backstop forget.
	backstop := nil
]

{ #category : 'accessing' }
AsyncJob >> session [
	"The token of the session I was made in (AsyncJobs class>>#session)"

	^ session
]

{ #category : 'initialization' }
AsyncJob >> setKey: anInteger owner: anOwner session: aSession collects: aBoolean [

	key := anInteger.
	owner := anOwner.
	session := aSession.
	collects := aBoolean.
	state := #new.
	progress := 0.
	collected := false.
	discarded := false
]

{ #category : 'accessing' }
AsyncJob >> state [
	"#new, #queued, #running (asked to the VM), #done, #failed, #cancelled (once delivered), or #stale"

	| buffer answer |
	self checkSession.
	(self isFinishedState or: [ id isNil or: [ discarded ] ]) ifTrue: [ ^ state ].
	buffer := Array new: 2.
	answer := AsyncJobsPrimitives primState: id into: buffer.
	answer ifNil: [ ^ state ].
	^ #( #queued #running #done #failed #cancelled ) at: answer + 1 ifAbsent: [ state ]
]

{ #category : 'actions' }
AsyncJob >> submitWith: aBlock [
	"Submit me: aBlock, with my key, runs the owner's submit primitive and answers the VM's id. Answer myself. When aBlock fails I am forgotten and its error goes on; when the submitter is terminated after aBlock answered the id and before AsyncJobs knows it, the job is discarded (nothing else could discard it). A job discarded before its submit is refused (AsyncJobError)"

	| anId handedOff |
	discarded ifTrue: [
		^ AsyncJobError new
			  job: self;
			  signal: 'the job was discarded before its submit' ].
	handedOff := false.
	[
	anId := aBlock value: key.
	self id: anId.
	handedOff := true ] ifCurtailed: [
		handedOff ifFalse: [
			AsyncJobs forget: self.
			discarded := true.
			anId ifNotNil: [ self discardId: anId ] ] ]
]

{ #category : 'evaluating' }
AsyncJob >> value [
	"= wait"

	^ self wait
]

{ #category : 'waiting' }
AsyncJob >> wait [
	"My result, once I finished; or signals AsyncJobFailed, AsyncJobCancelled, AsyncJobStale (and AsyncJobError inside the dispatcher, VMWaitInCallback on WebAssembly inside an FFI callback)"

	^ self result
]

{ #category : 'private' }
AsyncJob >> waitUntilDone [
	"Block until my end is delivered"

	| mine |
	self isDone ifTrue: [ ^ self ].
	AsyncJobs checkMayWait.
	AsyncJobs ensureDispatcher.
	AsyncJobs kickStepper.
	mine := Semaphore new.
	[ (self addWaiter: mine) ifTrue: [ mine wait ] ] ifCurtailed: [ self removeWaiter: mine ]
]

{ #category : 'waiting' }
AsyncJob >> waitTimeout: milliseconds [
	"True when I finished within milliseconds; signals nothing (answers at once whether I finished inside the dispatcher, and on WebAssembly inside an FFI callback)"

	| mine |
	self isDone ifTrue: [ ^ true ].
	(Processor activeProcess == AsyncJobs dispatcherProcess or: [ VMServices mayWait not ]) ifTrue: [ ^ false ].
	AsyncJobs ensureDispatcher.
	AsyncJobs kickStepper.
	mine := Semaphore new.
	[ (self addWaiter: mine) ifTrue: [ mine waitTimeoutMilliseconds: milliseconds ] ] ensure: [ self removeWaiter: mine ].
	^ self isDone
]

{ #category : 'private' }
AsyncJob >> wake: semaphores run: blocks [

	semaphores ifNotNil: [ semaphores do: [ :each | each signal ] ].
	blocks ifNotNil: [
		blocks do: [ :each | [ each key cull: self ] forkAt: each value named: 'AsyncJob whenDone:' ] ]
]

{ #category : 'waiting' }
AsyncJob >> whenDone: aBlock [
	"Evaluate aBlock cull: self in a new process, at the priority of the active process, once I finished (at once if I had); I am held until then. As a wait does, a queued block makes sure that the dispatcher (and in slice mode the stepper) runs, so that a dispatcher halted in a debugger does not keep it from running"

	| now |
	self checkSession.
	now := AsyncJobs critical: [
		       self isFinishedState
			       ifTrue: [ true ]
			       ifFalse: [
				       (handlers ifNil: [ handlers := OrderedCollection new ]) add: aBlock -> Processor activePriority.
				       AsyncJobs hold: self.
				       false ] ].
	now ifTrue: [ ^ self wake: nil run: { aBlock -> Processor activePriority } ].
	AsyncJobs ensureDispatcher.
	AsyncJobs kickStepper
]
