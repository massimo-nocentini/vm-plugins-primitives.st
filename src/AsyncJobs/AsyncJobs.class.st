"
I am the image's half of the pool of asynchronous jobs of the VM core (pharo-vm: `include/pharovm/asyncJobs.h`, `src/common/sqAsyncJobs.c`, `plugins/AsyncJobsPlugin`, `docs/AsyncJobs.md`), on my class side. A plugin describes long native work as steps over a state it owns; natively the VM runs them on a pool of threads (`min(4, CPUs)` by default), with `threads: 0` and on WebAssembly in slices on the VM thread; the image sees one `AsyncJob` per job.

- `isAvailable`: the VM has the `AsyncJobsPlugin` (protocol 1); else every submit signals `AsyncJobsUnavailable`;
- `threads`, `threads:` (0..64, nil for the VM's default; 0 is slice mode: my stepper runs the steps at `Processor userBackgroundPriority`, 20 ms at a time), `info` (a Dictionary: the VM's counters and mine);
- `newJobFor: anOwner`: a new `AsyncJob`, registered under a fresh key before the owner's submit primitive runs (`AsyncJob>>#submitWith:`); its owner answers `collectAsyncJob:` (the result, collected once from the plugin's C state) and `errorTextFor:` (the text of a failure code);
- `probe: kind arg: anInteger`: a probe job of the plugin (`#noop`, `#spin` and `#sleep` anInteger microseconds, `#fail` with the code anInteger negated), for the tests and the benchmarks; `#spin` counts microseconds of wall-clock time from its first step (a thread that is descheduled still counts), and its progress is that count;
- `ensureDispatcher`: every submit, every wait and every `whenDone:` sends it, so that a dispatcher (or a slice-mode stepper) that was suspended (halted in a debugger, sent `suspend`) is replaced; a dispatcher or a stepper that is terminated (by the debugger, by a user) starts its successor itself, so that the waits already blocked end too, unless the pool was unloaded meanwhile (`unload`).

The VM signals ONE external semaphore when a job finishes (when its completion ring goes from empty to non-empty). My dispatcher process, at `Processor lowIOPriority`, drains the ring (`AsyncJobsPrimitives primNextFinishedInto:`, up to 1,024 records at a time) and, for each record `{clientKey, state, value}`: when the job is alive, stores its state and value, wakes its waiters, forks its `whenDone:` blocks and removes the key from my tables (so that a long pipeline does not grow them), and discards the C side at once when nothing is to be collected (a failed or cancelled job, a probe); a done job whose owner collects keeps its key in `Jobs` and its id in `Delivered` until its result is collected or it is discarded, and when the image collected the job before that (dropped done, only polled with `isDone` or `waitTimeout:`), the dispatcher discards its C side after the next garbage collection (`sweepDelivered`; no `FinalizationRegistry`, SPEC DA-11); when the image collected the `AsyncJob` before its record came, it discards the C side (by the id kept under its key). An error in the delivery of one record is dropped, so that the records after it are delivered and the dispatcher is never halted. It never runs the code of an owner or of a user, and never signals the errors of the jobs: `AsyncJob>>#wait` and `#result` do, in the waiting process. A wait inside the dispatcher signals `AsyncJobError`.

`Jobs` is a WeakValueDictionary from key to job (a job that no one holds is collected), `Ids` the ids of the submitted jobs by key until their records come, `Delivered` those of the done jobs whose results are still to collect, `Swept` the state of the last sweep of `Delivered`, `SweepAlarm` the pending process that wakes the dispatcher a second after a drain left `Delivered` not empty (so that dropped jobs are swept when no job ends any more; a submit that finds the VM's table full sweeps too, and runs again when it discarded some), `Held` the jobs that have `whenDone:` blocks or a waiting process (held until their blocks run and their waiters wake: a process blocked on a job's Semaphore is reachable only through the job). `Lock`, a Mutex, guards them and the configuration.

I am a system class of the SessionManager: at a resuming start (`startUp: true`) the VM has no trace of the jobs of the earlier session; I forget them, mark them stale (their waiters wake and get `AsyncJobStale`), and, when the earlier session had configured the pool, register a fresh semaphore, configure the pool again (with `threads:` as it was set) and start a fresh dispatcher (and stepper). Each `AsyncJob` holds the token of its session (`session`) and never passes an id of an earlier session to the VM. A save while jobs run needs nothing: their inputs and outputs are C memory. Nothing is done at quit: the threads end with the process.

What it costs (pharo-vm gate G-A, native Cog VM, 2026-12-06): a job's round trip 13-21 us; 10,000 jobs in flight 5.6-7.4 us per job, of which the submit primitive is 2.4-3.3 us and my registration and delivery about 3 us (more than the 3 us per job the gate wanted, accepted: nothing for jobs of milliseconds such as zstd's 1 MiB steps). A zstd compression on the pool keeps a 1 ms ticker at 95-100 % of its idle rate, against 17-23 % with `threads: 0`. pharo-vm's `docs/AsyncJobs.md` has the C side and the whole gate.
"
Class {
	#name : 'AsyncJobs',
	#superclass : 'Object',
	#classVars : [
		'Available',
		'ConfiguredBefore',
		'Dispatcher',
		'Held',
		'Delivered',
		'Ids',
		'Jobs',
		'Lock',
		'Mode',
		'NextKey',
		'PoolIndex',
		'PoolSemaphore',
		'Session',
		'SessionOf',
		'Stepper',
		'StepperSemaphore',
		'SweepAlarm',
		'Swept',
		'Threads'
	],
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}

{ #category : 'private' }
AsyncJobs class >> armSweepAlarm [
	"Unless one is pending, start an alarm that wakes the dispatcher a second from now (it signals the pool's semaphore of that moment: a new session or an unload may have replaced it meanwhile): Delivered holds jobs, and the image may drop them when no job ends any more. One Delay per second at most, not one per drain"

	SweepAlarm ifNotNil: [ ^ self ].
	SweepAlarm := [
	              [ (Delay forMilliseconds: 1000) wait ] ensure: [ SweepAlarm := nil ].
	              PoolSemaphore ifNotNil: [ :semaphore | semaphore signal ] ]
		              forkAt: Processor lowIOPriority
		              named: 'AsyncJobs sweep alarm'
]

{ #category : 'waiting' }
AsyncJobs class >> checkMayWait [
	"Signal an error when the active process must not block waiting for a job: AsyncJobError in my dispatcher (nothing would deliver the end of the job), VMWaitInCallback on WebAssembly inside an FFI callback (no step runs until the callback returns)"

	Processor activeProcess == Dispatcher ifTrue: [
		AsyncJobError signal: 'a wait in the dispatcher of AsyncJobs, which delivers the ends of the jobs, would never end' ].
	VMServices checkMayWait
]

{ #category : 'owner protocol' }
AsyncJobs class >> collectAsyncJob: aJob [
	"The result of a probe job: the value of its record (its progress in microseconds for #spin and #sleep, 0 for #noop)"

	^ aJob finishedValue
]

{ #category : 'private' }
AsyncJobs class >> critical: aBlock [

	^ (Lock ifNil: [ Lock := Mutex new ]) critical: aBlock
]

{ #category : 'private' }
AsyncJobs class >> dispatchOn: aSemaphore [
	"The loop of the dispatcher: drain the completion ring, then wait until the VM signals that it is no longer empty (or, while Delivered holds jobs, until an alarm a second later: armSweepAlarm). A dispatcher that was replaced (ensureDispatcher found it suspended) passes the signal on to its successor and ends"

	| buffer me |
	buffer := Array new: 3 * 1024.
	me := Processor activeProcess.
	[
	[ self drainInto: buffer ]
		on: AsyncJobError
		do: [ :error | error return: nil ].
	"while done jobs wait for their results, an alarm wakes me a second later, so that the drain sweeps the ones the image dropped (sweepDeliveredIfCollected) also when no job ends any more"
	(Delivered isNil or: [ Delivered isEmpty ]) ifFalse: [ self armSweepAlarm ].
	aSemaphore wait.
	Dispatcher == me ] whileTrue.
	aSemaphore signal
]

{ #category : 'testing' }
AsyncJobs class >> dispatcher: aProcess during: aBlock [
	"The value of aBlock, while aProcess counts as my dispatcher, for the tests (the running dispatcher goes on)"

	| saved |
	saved := Dispatcher.
	Dispatcher := aProcess.
	^ aBlock ensure: [ Dispatcher := saved ]
]

{ #category : 'accessing' }
AsyncJobs class >> dispatcherProcess [
	"The process that delivers the ends of the jobs, or nil before the first submit of the session"

	^ Dispatcher
]

{ #category : 'private' }
AsyncJobs class >> dispatcherEnded: aProcess [
	"The dispatcher aProcess ended (terminated by a user or the debugger): when it is still the dispatcher, start its successor at once, which drains the ring, so that the processes already waiting for a job wake (stopProcesses and unload forget the dispatcher before they terminate it, and a replaced one is no longer the dispatcher). Runs in the unwinding of aProcess, so the restart runs in a process of its own, which tests again under the lock, at once with the restart, that aProcess is still the dispatcher and the pool still configured: an unload that ran meanwhile (it holds the lock while it stops the processes) is not undone"

	Dispatcher == aProcess ifFalse: [ ^ self ].
	[
	[
	self critical: [
		(Dispatcher == aProcess and: [ PoolIndex notNil ]) ifTrue: [
			"aProcess may not be terminated yet (it unwinds): forget it, so that ensureDispatcher starts another"
			Dispatcher := nil.
			self ensureDispatcher ] ] ]
		on: AsyncJobError
		do: [ :error | error return: nil ] ]
		forkAt: Processor lowIOPriority
		named: 'AsyncJobs dispatcher restart'
]

{ #category : 'private' }
AsyncJobs class >> drainInto: anArray [
	"Deliver every record of the completion ring, then sweep Delivered when garbage collections ran since the last sweep. In slice mode, wake the stepper after records came: the end of a job of a lane makes the next job of that lane runnable (laneAdvance), with no submit to wake the stepper, which may sleep since a slice that found nothing to run (a worker ran the first job when threads: 0 was set)"

	| n delivered |
	delivered := false.
	[
	n := AsyncJobsPrimitives primNextFinishedInto: anArray.
	n > 0 ] whileTrue: [
		delivered := true.
		1 to: n do: [ :index |
			"an error in the delivery of one record (a bug) must not cost the records after it, nor stop the dispatcher in a debugger"
			[
			self
				finished: (anArray at: 3 * index - 2)
				state: (anArray at: 3 * index - 1)
				value: (anArray at: 3 * index) ]
				on: Error
				do: [ :error | error return: nil ] ] ].
	(delivered and: [ Mode = 2 ]) ifTrue: [ self kickStepper ].
	(Delivered isNil or: [ Delivered isEmpty ]) ifFalse: [
		[ self sweepDeliveredIfCollected ]
			on: Error
			do: [ :error | error return: nil ] ]
]

{ #category : 'private' }
AsyncJobs class >> ensureConfiguredLocked [
	"Register the pool's semaphore and configure the pool, once per session; signal AsyncJobsUnavailable without the plugin"

	self isAvailableLocked ifFalse: [ ^ AsyncJobsUnavailable signal ].
	PoolIndex ifNotNil: [ ^ self ].
	PoolSemaphore := Semaphore new.
	PoolIndex := Smalltalk registerExternalObject: PoolSemaphore.
	[
	AsyncJobsPrimitives primConfigureThreads: (Threads ifNil: [ -1 ]) semaphoreIndex: PoolIndex.
	Mode := AsyncJobsPrimitives primInfo at: 3 ] ifCurtailed: [
		Smalltalk unregisterExternalObject: PoolSemaphore.
		PoolSemaphore := PoolIndex := nil ]
]

{ #category : 'dispatcher' }
AsyncJobs class >> ensureDispatcher [
	"Configure the pool for this session if needed, and start the dispatcher (and, in slice mode, the stepper) unless it runs: a dispatcher or a stepper that is terminated or suspended (halted in a debugger, sent suspend) is replaced. Every submit, every wait and every whenDone: sends it; a dispatcher or a stepper that is terminated starts its successor itself (dispatcherEnded:, stepperEnded:), so that the waits already blocked end too. A new process is assigned to Dispatcher (Stepper) before it is resumed: at its priority it runs at once, and it ends as soon as it finds that it is not the dispatcher. Signal AsyncJobsUnavailable without the plugin"

	self critical: [
		self ensureConfiguredLocked.
		(Dispatcher isNil or: [ Dispatcher isTerminated or: [ Dispatcher isSuspended ] ]) ifTrue: [
			Dispatcher := self newDispatcher.
			Dispatcher resume ].
		Mode = 2
			ifTrue: [
				(Stepper isNil or: [ Stepper isTerminated or: [ Stepper isSuspended ] ]) ifTrue: [
					Stepper := self newStepper.
					Stepper resume ] ]
			ifFalse: [ self stopStepper ] ]
]

{ #category : 'owner protocol' }
AsyncJobs class >> errorTextFor: anInteger [
	"The text of the failure of a probe job"

	^ 'the probe failed with the code ' , anInteger printString
]

{ #category : 'private' }
AsyncJobs class >> finished: key state: stateCode value: anInteger [
	"Deliver a record of the completion ring"

	| job id ending |
	self critical: [
		job := Jobs at: key ifAbsent: [ nil ].
		id := Ids removeKey: key ifAbsent: [ nil ].
		"the end is stored under the same lock that removes the key: a submitter that finds the key gone (submitted:) finds the job done"
		job ifNotNil: [ ending := job endLocked: stateCode value: anInteger ].
		(job notNil and: [ job discardsWhenFinished not ])
			ifTrue: [
				"done, its result to collect: the key stays in Jobs, which holds the job weakly, and its id goes to Delivered (or there from submitted:, when the record came first), so that sweepDelivered discards it if the image drops the job"
				id ifNotNil: [ Delivered at: key put: id ] ]
			ifFalse: [ Jobs removeKey: key ifAbsent: [ nil ] ] ].
	job ifNil: [
		"the image collected the job (or discarded it, which forgot its id)"
		id ifNotNil: [ AsyncJobsPrimitives primDiscard: id ].
		^ self ].
	ending ifNotNil: [ job wake: ending first run: ending last ].
	id ifNil: [ ^ self ]. "the submitter goes on with the id (submitted:)"
	job discardsWhenFinished ifTrue: [ job discardFinished ]
]

{ #category : 'private' }
AsyncJobs class >> collected: aJob [
	"aJob's result was collected (AsyncJob>>#collectedResult): it leaves Delivered and Jobs. Also when its id is not in Delivered yet: its record came before its submitter went on, and another process collected it before submitted:, which then finds the key gone and leaves nothing behind"

	self critical: [
		Delivered ifNotNil: [ Delivered removeKey: aJob key ifAbsent: [ nil ] ].
		(Jobs notNil and: [ (Jobs at: aJob key ifAbsent: [ nil ]) == aJob ]) ifTrue: [ Jobs removeKey: aJob key ] ]
]

{ #category : 'private' }
AsyncJobs class >> forget: aJob [
	"Remove aJob from my tables (a failed submit, a discard)"

	self critical: [
		Jobs ifNotNil: [
			(Jobs at: aJob key ifAbsent: [ nil ]) == aJob ifTrue: [ Jobs removeKey: aJob key ].
			Ids removeKey: aJob key ifAbsent: [ nil ].
			Delivered removeKey: aJob key ifAbsent: [ nil ].
			Held remove: aJob ifAbsent: [ nil ] ] ]
]

{ #category : 'private' }
AsyncJobs class >> hold: aJob [
	"Keep aJob until its whenDone: blocks ran and its waiters woke (the lock is held)"

	Held add: aJob
]

{ #category : 'class initialization' }
AsyncJobs class >> initialize [

	Lock ifNil: [ Lock := Mutex new ].
	NextKey ifNil: [ NextKey := 0 ].
	"an image that ran an earlier version of mine in this session has its tables but not Delivered"
	(Jobs notNil and: [ Delivered isNil ]) ifTrue: [ Delivered := Dictionary new ].
	SessionManager default registerSystemClassNamed: self name
]

{ #category : 'accessing' }
AsyncJobs class >> info [
	"The pool, as a Dictionary: the VM's counters (#protocol #version #mode #threads #maxThreads #cpus #queued #running #finished #submitted #completed #semaphore #ringHighWater; #finished counts the finished jobs not discarded) and mine (#jobs: the keys registered, #ids, #delivered: the done jobs whose results are still to collect, #held)"

	| slots info |
	slots := AsyncJobsPrimitives primInfo ifNil: [ ^ AsyncJobsUnavailable signal ].
	info := Dictionary new.
	#( #protocol #version #mode #threads #maxThreads #cpus #queued #running #finished #submitted #completed #semaphore #ringHighWater )
		doWithIndex: [ :name :index | info at: name put: (slots at: index) ].
	info at: #mode put: (#( #threads #slices #wasm ) at: (slots at: 3) ifAbsent: [ slots at: 3 ]).
	self critical: [
		self session.
		info
			at: #jobs put: Jobs size;
			at: #ids put: Ids size;
			at: #delivered put: Delivered size;
			at: #held put: Held size ].
	^ info
]

{ #category : 'testing' }
AsyncJobs class >> isAvailable [
	"True when the VM has the AsyncJobsPlugin, protocol 1 (asked once per session)"

	^ self critical: [ self isAvailableLocked ]
]

{ #category : 'private' }
AsyncJobs class >> isAvailableLocked [

	self session.
	^ Available ifNil: [
		  Available := AsyncJobsPrimitives primInfo
			               ifNil: [ false ]
			               ifNotNil: [ :info | (info at: 1) = 1 ] ]
]

{ #category : 'private' }
AsyncJobs class >> kickStepper [
	"Wake the stepper (slice mode): jobs were submitted"

	StepperSemaphore ifNotNil: [ :semaphore | semaphore isSignaled ifFalse: [ semaphore signal ] ]
]

{ #category : 'private' }
AsyncJobs class >> newDispatcher [
	"A new dispatcher, not resumed yet (ensureDispatcher assigns it first)"

	| semaphore process |
	semaphore := PoolSemaphore.
	process := [ [ self dispatchOn: semaphore ] ensure: [ self dispatcherEnded: process ] ] newProcess.
	process
		priority: Processor lowIOPriority;
		name: 'AsyncJobs dispatcher'.
	^ process
]

{ #category : 'jobs' }
AsyncJobs class >> newJobFor: anOwner [
	"A new AsyncJob of anOwner, registered under a fresh key; the owner then submits it (AsyncJob>>#submitWith:) and collects its result (anOwner collectAsyncJob: aJob) once it is done. Signal AsyncJobsUnavailable without the plugin"

	^ self newJobFor: anOwner collects: true
]

{ #category : 'jobs' }
AsyncJobs class >> newJobFor: anOwner collects: aBoolean [
	"A new AsyncJob of anOwner, registered under a fresh key; when aBoolean is false nothing is to be collected from the C side, which is discarded as soon as the job finishes"

	| job |
	self ensureDispatcher.
	job := AsyncJob new.
	self critical: [
		NextKey := NextKey + 1.
		job
			setKey: NextKey
			owner: anOwner
			session: Session
			collects: aBoolean.
		Jobs at: NextKey put: job ].
	^ job
]

{ #category : 'private' }
AsyncJobs class >> newStepper [
	"A new stepper, not resumed yet (ensureDispatcher assigns it first)"

	| semaphore process |
	semaphore := StepperSemaphore := Semaphore new.
	process := [ [ self stepOn: semaphore ] ensure: [ self stepperEnded: process ] ] newProcess.
	process
		priority: Processor userBackgroundPriority;
		name: 'AsyncJobs stepper'.
	^ process
]

{ #category : 'accessing' }
AsyncJobs class >> poolSemaphore [
	"The external semaphore that the VM signals when jobs finished (registered once per session), or nil"

	^ PoolSemaphore
]

{ #category : 'jobs' }
AsyncJobs class >> probe: kind arg: anInteger [
	"A submitted probe job of the AsyncJobsPlugin: kind #noop, #spin or #sleep anInteger microseconds (#sleep not on WebAssembly; #spin counts microseconds of wall-clock time from its first step), #fail with the code anInteger negated (anInteger >= 1). Its result is its value"

	| code |
	code := #( #noop #spin #sleep #fail ) indexOf: kind.
	code = 0 ifTrue: [ ^ self error: 'the probe kinds are #noop #spin #sleep #fail' ].
	^ (self newJobFor: self collects: false) submitWith: [ :key |
		  AsyncJobsPrimitives primSubmitProbe: code - 1 arg: anInteger key: key ]
]

{ #category : 'private' }
AsyncJobs class >> release: aJob [
	"aJob's whenDone: blocks and waiters are taken, or it has neither left (the lock is held)"

	Held ifNotNil: [ Held remove: aJob ifAbsent: [ nil ] ]
]

{ #category : 'private' }
AsyncJobs class >> resetSession [
	"Forget the jobs, the semaphore and the processes of an earlier session (the lock is held, or the image is starting); the jobs are marked stale. Answer whether the earlier session had configured the pool, which ConfiguredBefore keeps for startUp:"

	| old configured |
	old := IdentitySet new.
	Jobs ifNotNil: [ Jobs valuesDo: [ :each | each ifNotNil: [ old add: each ] ] ].
	Held ifNotNil: [ old addAll: Held ].
	configured := PoolIndex notNil.
	ConfiguredBefore := configured.
	self stopProcesses.
	PoolSemaphore ifNotNil: [ :semaphore | Smalltalk unregisterExternalObject: semaphore ].
	PoolSemaphore := PoolIndex := nil.
	Available := Mode := nil.
	Jobs := WeakValueDictionary new.
	Ids := Dictionary new.
	Delivered := Dictionary new.
	Swept := nil.
	Held := IdentitySet new.
	NextKey ifNil: [ NextKey := 0 ].
	Session := Object new.
	SessionOf := Smalltalk session.
	old do: [ :each | each beStale ].
	^ configured
]

{ #category : 'testing' }
AsyncJobs class >> forgetSession [
	"Forget the session, as a start of the image does: the next use (or startUp: true) resets it, as at a resuming start. For the tests: the VM keeps the jobs of this session"

	self critical: [ SessionOf := nil ]
]

{ #category : 'private' }
AsyncJobs class >> session [
	"The token of this session, which every AsyncJob of this session holds; a new one, and the jobs of the earlier one stale, when the image started again"

	SessionOf == Smalltalk session ifFalse: [
		self critical: [ SessionOf == Smalltalk session ifFalse: [ self resetSession ] ] ].
	^ Session
]

{ #category : 'system startup' }
AsyncJobs class >> shutDown: quitting [
	"Nothing: the jobs' inputs and outputs are C memory, which a save does not touch, and the threads end with the process"
]

{ #category : 'system startup' }
AsyncJobs class >> startUp: resuming [
	"At a resuming start the VM has no trace of the earlier session's jobs: mark them stale (their waiters wake and get AsyncJobStale), and when that session had configured the pool, configure it again with a fresh semaphore and start a fresh dispatcher. The reset happens once per session: a startup handler that ran before me and used the jobs (a submit resets the session, session) already did it, and its jobs belong to this session"

	| restart |
	resuming ifFalse: [ ^ self ].
	restart := self critical: [
		           | configured |
		           SessionOf == Smalltalk session ifFalse: [ self resetSession ].
		           "taken once: a later startUp: true of this session (after an unload, say) does not configure the pool again from it"
		           configured := ConfiguredBefore == true.
		           ConfiguredBefore := false.
		           configured ].
	restart ifTrue: [
		[ self ensureDispatcher ]
			on: AsyncJobError
			do: [ :error | error return: nil ] ]
]

{ #category : 'private' }
AsyncJobs class >> stepOn: aSemaphore [
	"The loop of the stepper (slice mode, threads: 0): run steps 20 ms at a time while jobs are runnable, then wait for a submit. A stepper that was replaced (ensureDispatcher found it suspended) ends; an AsyncJobError of a slice (the plugin unloaded under it) counts as no runnable job left"

	| me |
	me := Processor activeProcess.
	[ Stepper == me ] whileTrue: [
		[
		([ AsyncJobsPrimitives primRunSlice: 20 ]
			 on: AsyncJobError
			 do: [ :error | error return: 0 ]) > 0 and: [ Stepper == me ] ] whileTrue: [ Processor yield ].
		Stepper == me ifTrue: [ aSemaphore wait ] ]
]

{ #category : 'jobs' }
AsyncJobs class >> sweepDelivered [
	"Discard the C side of the done jobs whose results were to collect and that the image collected (dropped without result or discard). The dispatcher sends it after garbage collections (sweepDeliveredIfCollected); answer how many were discarded"

	| dead |
	dead := self critical: [
		        | found |
		        found := OrderedCollection new.
		        Delivered ifNotNil: [
			        Delivered keysAndValuesDo: [ :key :id | (Jobs at: key ifAbsent: [ nil ]) ifNil: [ found add: key -> id ] ].
			        found do: [ :each |
				        Delivered removeKey: each key.
				        Jobs removeKey: each key ifAbsent: [ nil ] ].
			        Swept := {
				                 self garbageCollections.
				                 Delivered size.
				                 Time millisecondClockValue } ].
		        found ].
	dead do: [ :each |
		[ AsyncJobsPrimitives primDiscard: each value ]
			on: AsyncJobError
			do: [ :error | error return: nil ] ].
	^ dead size
]

{ #category : 'private' }
AsyncJobs class >> sweepAtLimit [
	"A submit found the VM's table full: discard the done jobs that the image dropped (after a full garbage collection when no dropped one was known yet); answer how many were discarded, so that the submit is tried again when there were some (AsyncJobsPrimitives class>>#signalSubmitFailure:in:)"

	| swept |
	swept := self sweepDelivered.
	swept > 0 ifTrue: [ ^ swept ].
	Smalltalk garbageCollect.
	^ self sweepDelivered
]

{ #category : 'private' }
AsyncJobs class >> sweepDeliveredIfCollected [
	"sweepDelivered when garbage collections ran since the last sweep (only they drop jobs) and either Delivered grew since then (doubled, or by 4,096 entries: the VM holds 65,536 jobs, so a doubling of more than 32,768 could never come) or a second passed: a sweep reads every entry, so that many results held by the image are not read again at every drain"

	| gcs last |
	gcs := self garbageCollections.
	Swept ifNil: [ ^ self sweepDelivered ].
	last := Swept at: 2.
	(Swept first = gcs or: [
		 Delivered size < (2 * last min: last + 4096) and: [ Time millisecondClockValue - (Swept at: 3) < 1000 ] ]) ifTrue: [ ^ 0 ].
	^ self sweepDelivered
]

{ #category : 'private' }
AsyncJobs class >> garbageCollections [
	"The full and young-space garbage collections the VM ran since it started"

	^ (Smalltalk vm parameterAt: 7) + (Smalltalk vm parameterAt: 9)
]

{ #category : 'private' }
AsyncJobs class >> stepperEnded: aProcess [
	"The stepper aProcess ended (terminated by a user or the debugger): when it is still the stepper, start its successor, as dispatcherEnded: does for the dispatcher, so that the jobs already submitted in slice mode still run"

	Stepper == aProcess ifFalse: [ ^ self ].
	[
	[
	self critical: [
		(Stepper == aProcess and: [ PoolIndex notNil ]) ifTrue: [
			Stepper := StepperSemaphore := nil.
			self ensureDispatcher.
			self kickStepper ] ] ]
		on: AsyncJobError
		do: [ :error | error return: nil ] ]
		forkAt: Processor lowIOPriority
		named: 'AsyncJobs stepper restart'
]

{ #category : 'accessing' }
AsyncJobs class >> stepperProcess [
	"The process that runs the steps in slice mode (threads: 0), or nil"

	^ Stepper
]

{ #category : 'private' }
AsyncJobs class >> stopProcesses [
	"Stop the dispatcher (forgotten first, so that it starts no successor) and the stepper"

	Dispatcher ifNotNil: [ :process |
		Dispatcher := nil.
		process == Processor activeProcess ifFalse: [ process terminate ] ].
	self stopStepper
]

{ #category : 'private' }
AsyncJobs class >> stopStepper [
	"Stop the stepper, forgotten first, so that it starts no successor"

	Stepper ifNotNil: [ :process |
		Stepper := StepperSemaphore := nil.
		process == Processor activeProcess ifFalse: [ process terminate ] ].
	Stepper := StepperSemaphore := nil
]

{ #category : 'private' }
AsyncJobs class >> submitted: aJob [
	"The owner's submit primitive answered aJob's id: keep it under its key (in Ids, or in Delivered when its record came first and its result is to collect), so that the dispatcher can discard the job if the image collects it. When the key is gone, either the record came first (the job finished before the submitter went on; the dispatcher stored its end under the lock that removed the key, so it is done): discard the C side now if nothing is to be collected; or the job was discarded meanwhile (by another process, while the submit primitive ran): discard its id, which the discard may not have known"

	| registered |
	registered := self critical: [
		              (Jobs notNil and: [ (Jobs at: aJob key ifAbsent: [ nil ]) == aJob ])
			              ifTrue: [
				              "a done job whose result is to collect (its record came first) is kept for sweepDelivered"
				              aJob isFinishedState
					              ifTrue: [ aJob isDiscarded ifFalse: [ Delivered at: aJob key put: aJob id ] ]
					              ifFalse: [ Ids at: aJob key put: aJob id ].
				              true ]
			              ifFalse: [ false ] ].
	registered ifFalse: [
		aJob isDiscarded
			ifTrue: [ aJob discardId: aJob id ]
			ifFalse: [ (aJob isDone and: [ aJob discardsWhenFinished ]) ifTrue: [ aJob discardFinished ] ] ].
	Mode = 2 ifTrue: [ self kickStepper ]
]

{ #category : 'accessing' }
AsyncJobs class >> threads [
	"The threads of the pool: 0 in slice mode and on WebAssembly, and without the plugin"

	^ (AsyncJobsPrimitives primInfo ifNil: [ ^ 0 ]) at: 4
]

{ #category : 'accessing' }
AsyncJobs class >> threadsSetting [
	"The threads set by threads: (kept for the next sessions), or nil for the VM's default"

	^ Threads
]

{ #category : 'accessing' }
AsyncJobs class >> threads: anIntegerOrNil [
	"Set the threads of the pool: 0..64 (0: slice mode, my stepper runs the steps on the VM thread), or nil for the VM's default, min(4, CPUs). Kept for the next sessions too, once the VM took it. Signal AsyncJobsUnavailable without the plugin (the setting is then left as it was)"

	(anIntegerOrNil isNil or: [ anIntegerOrNil isInteger and: [ anIntegerOrNil between: 0 and: 64 ] ])
		ifFalse: [ ^ self error: 'the threads of the pool are 0 to 64, or nil' ].
	self critical: [
		| previous fresh |
		previous := Threads.
		Threads := anIntegerOrNil.
		[
		self isAvailableLocked ifFalse: [ AsyncJobsUnavailable signal ].
		"a first configuration of this session (ensureConfiguredLocked) takes Threads already"
		fresh := PoolIndex isNil.
		self ensureConfiguredLocked.
		fresh ifFalse: [
			AsyncJobsPrimitives
				primConfigureThreads: (anIntegerOrNil ifNil: [ 4 min: (AsyncJobsPrimitives primInfo at: 6) ])
				semaphoreIndex: -1.
			Mode := AsyncJobsPrimitives primInfo at: 3 ] ] ifCurtailed: [
			"not set: AsyncJobsUnavailable, or the VM refused"
			Threads := previous ] ].
	self ensureDispatcher.
	self kickStepper
]

{ #category : 'class initialization' }
AsyncJobs class >> unload [
	"Stop the processes, tell the VM to signal no semaphore, and leave the SessionManager"

	self critical: [
		self stopProcesses.
		PoolSemaphore ifNotNil: [ :semaphore |
			[ AsyncJobsPrimitives primConfigureThreads: -1 semaphoreIndex: 0 ]
				on: AsyncJobError
				do: [ :error | error return: nil ].
			Smalltalk unregisterExternalObject: semaphore ].
		PoolSemaphore := PoolIndex := nil.
		ConfiguredBefore := false ].
	SessionManager default unregisterClassNamed: self name
]
