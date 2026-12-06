"
I test the package `AsyncJobs` on the probe jobs of the `AsyncJobsPlugin` (noop, spin, sleep, fail): results and failures, waits with and without a timeout, cancels, many waiters, `whenDone:` blocks, the dispatcher (restarted by a wait, a wait inside it refused), the keys removed once 10,000 pipelined jobs finished, the discard of the jobs the image collected, the table full (65,536 jobs), slice mode (`threads: 0`), the unload of the plugin while a job runs, and a simulated restart (`AsyncJobs startUp: true`: the jobs stale, a new semaphore). The real save and restart are run by pharo-vm's `tests/async/restart.st`.

Every test that needs the plugin skips without it (`requirePlugin`); `testUnavailable` runs only without it. `tearDown` discards the jobs the test made and puts the pool's threads back.
"
Class {
	#name : 'AsyncJobsTest',
	#superclass : 'TestCase',
	#instVars : [
		'jobs',
		'threadsSetting',
		'owner'
	],
	#category : 'AsyncJobs-Tests',
	#package : 'AsyncJobs-Tests'
}

{ #category : 'accessing' }
AsyncJobsTest class >> defaultTimeLimit [

	^ 60 seconds
]

{ #category : 'helpers' }
AsyncJobsTest >> idle [
	"Wait until the pool has no queued, running or undiscarded job (the jobs of a test are all discarded)"

	self waitUntil: [
		| info |
		info := AsyncJobs info.
		(info at: #queued) + (info at: #running) + (info at: #finished) = 0 and: [ (info at: #jobs) = 0 ] ].
	^ AsyncJobs info
]

{ #category : 'helpers' }
AsyncJobsTest >> keep: aJob [

	jobs add: aJob.
	^ aJob
]

{ #category : 'helpers' }
AsyncJobsTest >> probe: kind arg: anInteger [

	^ self keep: (AsyncJobs probe: kind arg: anInteger)
]

{ #category : 'helpers' }
AsyncJobsTest >> requirePlugin [

	AsyncJobs isAvailable ifFalse: [ self skip: 'the VM has no AsyncJobsPlugin' ]
]

{ #category : 'running' }
AsyncJobsTest >> setUp [

	super setUp.
	jobs := OrderedCollection new.
	owner := AsyncJobsTestOwner new.
	threadsSetting := #unchanged
]

{ #category : 'helpers' }
AsyncJobsTest >> spin: microseconds [
	"A spin job of the test owner, whose C side waits for its collection"

	^ self keep: (owner probe: 1 arg: microseconds)
]

{ #category : 'running' }
AsyncJobsTest >> tearDown [

	jobs do: [ :each |
		[ each discard ]
			on: Error
			do: [ :error | error return: nil ] ].
	threadsSetting == #unchanged ifFalse: [ AsyncJobs threads: threadsSetting ].
	super tearDown
]

{ #category : 'helpers' }
AsyncJobsTest >> threads: anInteger [
	"Set the pool's threads for this test; tearDown puts them back"

	threadsSetting == #unchanged ifTrue: [ threadsSetting := AsyncJobs threadsSetting ].
	AsyncJobs threads: anInteger
]

{ #category : 'helpers' }
AsyncJobsTest >> waitUntil: aBlock [

	| deadline |
	deadline := Time millisecondClockValue + 20000.
	[ aBlock value ] whileFalse: [
		Time millisecondClockValue > deadline ifTrue: [ ^ self fail: 'timed out' ].
		(Delay forMilliseconds: 2) wait ]
]

{ #category : 'helpers' }
AsyncJobsTest >> waitUntilRunning: aJob [

	self waitUntil: [ aJob state == #running ]
]

{ #category : 'tests' }
AsyncJobsTest >> testCancelQueued [
	"With one thread the second job waits queued behind the first, and a cancel ends it before it ran. On WebAssembly vm_resume runs every runnable job in turn (no job waits behind another): both run, and the cancel ends the second there"

	| first second |
	self requirePlugin.
	self threads: 1.
	first := self spin: 10000000.
	second := self spin: 10000000.
	self waitUntilRunning: first.
	(AsyncJobs info at: #mode) == #wasm
		ifTrue: [ self waitUntilRunning: second ]
		ifFalse: [ self assert: second state equals: #queued ].
	self assert: second cancel.
	self should: [ second wait ] raise: AsyncJobCancelled.
	self assert: second state equals: #cancelled.
	self assert: first cancel.
	self should: [ first wait ] raise: AsyncJobCancelled
]

{ #category : 'tests' }
AsyncJobsTest >> testCancelRunning [

	| job |
	self requirePlugin.
	job := self spin: 10000000.
	self waitUntilRunning: job.
	self assert: job cancel.
	self should: [ job wait ] raise: AsyncJobCancelled.
	self assert: job isDone.
	self assert: job state equals: #cancelled.
	self deny: job cancel.
	"its C side was discarded at its end: nothing to collect"
	self assert: (AsyncJobsPrimitives primState: job id into: (Array new: 2)) isNil
]

{ #category : 'tests' }
AsyncJobsTest >> testCollectedOnce [

	| job first |
	self requirePlugin.
	job := self keep: (owner probe: 0 arg: 0).
	first := job wait.
	self assert: first equals: #( #collected 0 ).
	self assert: job result identicalTo: first.
	self assert: job value identicalTo: first.
	self assert: owner collections equals: 1.
	self assert: job isDiscarded.
	self assert: (AsyncJobsPrimitives primState: job id into: (Array new: 2)) isNil
]

{ #category : 'tests' }
AsyncJobsTest >> testDiscardRunning [

	| job waiter outcome |
	self requirePlugin.
	job := self spin: 10000000.
	self waitUntilRunning: job.
	waiter := [
	          outcome := [ job wait ]
		                     on: AsyncJobError
		                     do: [ :error | error class ] ] forkAt: Processor activePriority + 1.
	job discard.
	self waitUntil: [ outcome notNil ].
	self assert: outcome equals: AsyncJobCancelled.
	self assert: job state equals: #cancelled.
	self assert: job isDiscarded.
	self assert: (AsyncJobsPrimitives primState: job id into: (Array new: 2)) isNil.
	self idle
]

{ #category : 'tests' }
AsyncJobsTest >> testDispatcherRestartedByWait [

	| job old |
	self requirePlugin.
	job := self spin: 100000.
	old := AsyncJobs dispatcherProcess.
	old terminate.
	self assert: old isTerminated.
	self assert: job wait equals: { #collected. job finishedValue }.
	self assert: job finishedValue >= 100000.
	self deny: AsyncJobs dispatcherProcess identicalTo: old.
	self deny: AsyncJobs dispatcherProcess isTerminated.
	self assert: AsyncJobs dispatcherProcess priority equals: Processor lowIOPriority
]

{ #category : 'tests' }
AsyncJobsTest >> testDispatcherTerminatedWhileWaitersBlock [
	"A process already blocked in wait when the dispatcher is terminated still gets its result: the terminated dispatcher starts its successor, without another wait or submit"

	| job result waiter old |
	self requirePlugin.
	job := self spin: 200000.
	waiter := [ result := job wait ] forkAt: Processor activePriority.
	self waitUntil: [ (job instVarNamed: #waiters) notNil ].
	old := AsyncJobs dispatcherProcess.
	old terminate.
	self waitUntil: [ result notNil ].
	self assert: result equals: { #collected. job finishedValue }.
	self deny: AsyncJobs dispatcherProcess identicalTo: old.
	self deny: AsyncJobs dispatcherProcess isTerminated
]

{ #category : 'tests' }
AsyncJobsTest >> testSuspendedDispatcherReplaced [
	"A dispatcher that is suspended (halted in a debugger) is replaced by the next wait; once resumed, it hands the signals on and the jobs are still delivered"

	| job old |
	self requirePlugin.
	job := self spin: 100000.
	old := AsyncJobs dispatcherProcess.
	old suspend.
	[
	self assert: (job waitTimeout: 5000).
	self deny: AsyncJobs dispatcherProcess identicalTo: old.
	self assert: AsyncJobs dispatcherProcess priority equals: Processor lowIOPriority ] ensure: [ old resume ].
	1 to: 20 do: [ :i | self assert: ((self spin: 1000) waitTimeout: 5000) ]
]

{ #category : 'tests' }
AsyncJobsTest >> testSuspendedDispatcherWithExcessSignal [
	"A dispatcher halted (in a debugger) between its last drain and its wait, with one signal of the pool's semaphore not consumed: the dispatcher that replaces it, started by a submit of a process of lower priority, runs at once, drains nothing and waits; it must be the dispatcher by then, or it ends and the first wait times out"

	| old job |
	self requirePlugin.
	(self probe: #noop arg: 0) wait.
	(Delay forMilliseconds: 50) wait.
	old := AsyncJobs dispatcherProcess.
	old suspend.
	[
	AsyncJobs poolSemaphore signal.
	job := self spin: 100000.
	self deny: AsyncJobs dispatcherProcess identicalTo: old.
	self deny: AsyncJobs dispatcherProcess isTerminated.
	self assert: (job waitTimeout: 5000) ] ensure: [ old resume ]
]

{ #category : 'tests' }
AsyncJobsTest >> testWhenDoneWithSuspendedDispatcher [
	"A whenDone: block registered while the dispatcher is suspended (halted in a debugger) runs: whenDone: replaces the dispatcher as a wait does"

	| job old ran |
	self requirePlugin.
	job := self spin: 200000.
	old := AsyncJobs dispatcherProcess.
	old suspend.
	[
	ran := false.
	job whenDone: [ ran := true ].
	self waitUntil: [ ran ] ] ensure: [ old resume ]
]

{ #category : 'tests' }
AsyncJobsTest >> testSuspendedStepperReplaced [
	"Slice mode: a stepper halted (in a debugger) is replaced by the next wait, which then ends"

	| old job |
	self requirePlugin.
	(AsyncJobs info at: #mode) == #wasm ifTrue: [ self skip: 'the VM runs the steps on WebAssembly' ].
	self threads: 0.
	(self probe: #noop arg: 0) wait.
	old := AsyncJobs stepperProcess.
	old suspend.
	[
	job := self probe: #spin arg: 100000.
	self assert: (job waitTimeout: 5000).
	self deny: AsyncJobs stepperProcess identicalTo: old ] ensure: [ old resume ].
	"the old one, resumed, ends: it is no longer the stepper"
	self waitUntil: [ old isTerminated ].
	self assert: ((self probe: #spin arg: 1000) waitTimeout: 5000)
]

{ #category : 'tests' }
AsyncJobsTest >> testTerminatedStepperRestarted [
	"Slice mode: a stepper terminated while a process waits for a job starts its successor, and the wait ends"

	| job result old |
	self requirePlugin.
	(AsyncJobs info at: #mode) == #wasm ifTrue: [ self skip: 'the VM runs the steps on WebAssembly' ].
	self threads: 0.
	job := self probe: #spin arg: 300000.
	[ result := job waitTimeout: 10000 ] forkAt: Processor activePriority.
	(Delay forMilliseconds: 50) wait.
	old := AsyncJobs stepperProcess.
	old terminate.
	self waitUntil: [ result notNil ].
	self assert: result.
	self deny: AsyncJobs stepperProcess identicalTo: old.
	self deny: AsyncJobs stepperProcess isTerminated
]

{ #category : 'tests' }
AsyncJobsTest >> testStartUpAfterUnloadStartsNothing [
	"A resuming start reconfigures the pool once (the earlier session had configured it); after an unload, a later startUp: true of the same session (a test, a custom startup sequence) must not configure it again from that stale information"

	self requirePlugin.
	(self probe: #noop arg: 0) wait.
	[
	AsyncJobs forgetSession.
	AsyncJobs startUp: true.
	self assert: AsyncJobs poolSemaphore notNil.
	AsyncJobs unload.
	AsyncJobs startUp: true.
	self assert: AsyncJobs poolSemaphore isNil.
	self assert: AsyncJobs dispatcherProcess isNil ] ensure: [ AsyncJobs initialize ].
	self assert: (self probe: #noop arg: 0) wait equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testUnloadWhileTheDispatcherEnds [
	"The dispatcher terminated while unload holds the lock: its restart, which waits for the lock, finds that it is no longer the dispatcher and the pool no longer configured, and starts nothing"

	self requirePlugin.
	(self probe: #noop arg: 0) wait.
	[
	AsyncJobs critical: [
		AsyncJobs dispatcherProcess terminate.
		AsyncJobs unload ].
	(Delay forMilliseconds: 300) wait.
	self assert: AsyncJobs dispatcherProcess isNil.
	self assert: AsyncJobs poolSemaphore isNil.
	self assert: (AsyncJobs info at: #semaphore) equals: 0 ] ensure: [ AsyncJobs initialize ].
	self assert: (self probe: #noop arg: 0) wait equals: 0
]

{ #category : 'helpers' }
AsyncJobsTest >> finishedDelta: before [
	"The jobs finished and not discarded in the VM since before (an AsyncJobs info), once the pool is quiet"

	| info |
	(Delay forMilliseconds: 300) wait.
	info := AsyncJobs info.
	^ (info at: #finished) - (before at: #finished)
]

{ #category : 'tests' }
AsyncJobsTest >> testRecordBeforeTheSubmitterGoesOn [
	"The record of a job comes while its submitter is preempted between the submit primitive and submitted:, and the submitter runs again between the two halves of the delivery (the dispatcher removed the key and has not stored the end yet): the job must still be discarded, by one of them. Forced: a process of high priority holds the lock while the dispatcher waits for it, then waits for it again, so that it takes it back the moment the dispatcher's first critical: ends"

	| before job anId done |
	self requirePlugin.
	self idle.
	before := AsyncJobs info.
	job := AsyncJobs newJobFor: AsyncJobs collects: false.
	done := false.
	[
	AsyncJobs critical: [
		anId := AsyncJobsPrimitives primSubmitProbe: 0 arg: 0 key: job key.
		"the dispatcher drains the record and waits for the lock in finished:state:value:"
		(Delay forMilliseconds: 100) wait ].
	AsyncJobs critical: [  ].
	job id: anId.
	done := true ] forkAt: Processor timingPriority - 1.
	self waitUntil: [ done ].
	self assert: (self finishedDelta: before) equals: 0.
	self assert: job isDiscarded
]

{ #category : 'tests' }
AsyncJobsTest >> testCollectedBeforeSubmittedLeavesNothing [
	"A job whose owner collects ends before its submitter goes on, and another process (a whenDone: block, a waiter of higher priority) collects its result between the submitter's id: and submitted: (forced here in that order): its key and its id must leave AsyncJobs' tables, and the VM keeps nothing of it"

	| before job anId |
	self requirePlugin.
	self idle.
	before := AsyncJobs info.
	job := AsyncJobs newJobFor: owner.
	anId := AsyncJobsPrimitives primSubmitProbe: 0 arg: 0 key: job key.
	"the record came first: the dispatcher stored the end, and the key stays (no id known yet)"
	self waitUntil: [ job isDone ].
	"the submitter's id: stores the id, then is preempted before submitted:"
	job instVarNamed: 'id' put: anId.
	self assert: job result equals: { #collected. 0 }.
	AsyncJobs submitted: job.
	self assert: (AsyncJobs info at: #delivered) equals: (before at: #delivered).
	self assert: (AsyncJobs info at: #jobs) equals: (before at: #jobs).
	self assert: (self finishedDelta: before) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testDroppedResultsSweptWhileIdle [
	"Done jobs whose owner collects, polled with waitTimeout: and dropped, are discarded once the image collected them even when no job ends any more: while Delivered holds jobs the dispatcher wakes once a second and its drain sweeps"

	| before deadline |
	self requirePlugin.
	before := self idle.
	1 to: 20 do: [ :i | self assert: ((owner probe: 0 arg: 0) waitTimeout: 5000) ].
	self assert: (AsyncJobs info at: #delivered) equals: (before at: #delivered) + 20.
	Smalltalk garbageCollect.
	deadline := Time millisecondClockValue + 5000.
	[ (AsyncJobs info at: #delivered) > (before at: #delivered) and: [ Time millisecondClockValue < deadline ] ] whileTrue: [
		(Delay forMilliseconds: 50) wait ].
	self assert: (AsyncJobs info at: #delivered) equals: (before at: #delivered).
	self assert: (self finishedDelta: before) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testSweepAfterDeliveredGrewPastHalfTheTable [
	"After a sweep that left more than 32,768 entries in Delivered, a doubling can never come (the VM holds 65,536 jobs): a growth of 4,096 entries since that sweep triggers the next one, without waiting a second (white box: entries of jobs that the image dropped, with ids the VM does not know)"

	| saved swept |
	self requirePlugin.
	self idle.
	saved := AsyncJobs classPool at: #Swept.
	[
	AsyncJobs critical: [
		| delivered |
		delivered := AsyncJobs classPool at: #Delivered.
		1 to: 40000 + 4096 do: [ :i | delivered at: i negated put: (1 bitShift: 40) + i ].
		AsyncJobs classPool at: #Swept put: {
				AsyncJobs garbageCollections - 1.
				40000.
				Time millisecondClockValue } ].
	swept := AsyncJobs sweepDeliveredIfCollected ] ensure: [
		AsyncJobs critical: [
			| delivered |
			delivered := AsyncJobs classPool at: #Delivered.
			(delivered keys select: [ :each | each < 0 ]) do: [ :each | delivered removeKey: each ].
			AsyncJobs classPool at: #Swept put: saved ] ].
	self assert: swept equals: 40000 + 4096
]

{ #category : 'tests' }
AsyncJobsTest >> testDiscardBeforeSubmit [
	"A job discarded before its submit is refused; one discarded while its submit primitive runs (by another process) is discarded once its id is known: the VM keeps nothing of either"

	| before job |
	self requirePlugin.
	self idle.
	before := AsyncJobs info.
	job := AsyncJobs newJobFor: AsyncJobs collects: false.
	job discard.
	self
		should: [ job submitWith: [ :key | AsyncJobsPrimitives primSubmitProbe: 0 arg: 0 key: key ] ]
		raise: AsyncJobError.
	self assert: (self finishedDelta: before) equals: 0.
	job := AsyncJobs newJobFor: AsyncJobs collects: false.
	job submitWith: [ :key |
		| anId |
		anId := AsyncJobsPrimitives primSubmitProbe: 0 arg: 0 key: key.
		job discard.
		anId ].
	self assert: job isDiscarded.
	self assert: (self finishedDelta: before) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testSubmitterTerminatedAfterThePrimitive [
	"A submitter terminated after the submit primitive answered the id, before AsyncJobs knows it (stepped there, then terminated): the job is discarded, the VM keeps nothing of it"

	| before job process steps found context |
	self requirePlugin.
	self idle.
	before := AsyncJobs info.
	job := AsyncJobs newJobFor: AsyncJobs collects: false.
	process := [ job submitWith: [ :key | AsyncJobsPrimitives primSubmitProbe: 0 arg: 0 key: key ] ] newProcess.
	process priority: Processor userBackgroundPriority.
	steps := 0.
	found := false.
	[ found or: [ steps > 100000 ] ] whileFalse: [
		context := process suspendedContext.
		(context homeMethod == (AsyncJob >> #submitWith:) and: [ (context tempNamed: 'anId') notNil ])
			ifTrue: [ found := true ]
			ifFalse: [
				process step.
				steps := steps + 1 ] ].
	self assert: found.
	self assert: job id isNil.
	process terminate.
	self assert: job isDiscarded.
	self assert: (self finishedDelta: before) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testWaiterTerminatedAsItRegisters [
	"A waiter terminated right after its Semaphore was registered, back in the waiting method and before its wait (stepped there; a stop inside the critical: of the registration would leave the simulated Mutex owned by the stepping process): nothing stays registered, and the job is not held, for wait and waitTimeout: alike"

	#( #waitUntilDone #waitTimeout: ) do: [ :selector |
		| job process steps found |
		self requirePlugin.
		job := self spin: 3000000.
		process := [ selector == #waitUntilDone
			             ifTrue: [ job waitUntilDone ]
			             ifFalse: [ job waitTimeout: 10000 ] ] newProcess.
		process priority: Processor userBackgroundPriority.
		steps := 0.
		found := false.
		[ found or: [ steps > 100000 ] ] whileFalse: [
			(process suspendedContext homeMethod == (AsyncJob >> selector) and: [
				 (job instVarNamed: #waiters) ifNil: [ false ] ifNotNil: [ :list | list notEmpty ] ])
				ifTrue: [ found := true ]
				ifFalse: [
					process step.
					steps := steps + 1 ] ].
		self assert: found.
		process terminate.
		self assert: ((job instVarNamed: #waiters) ifNil: [ 0 ] ifNotNil: [ :list | list size ]) equals: 0.
		self assert: (AsyncJobs info at: #held) equals: 0.
		job discard ]
]

{ #category : 'tests' }
AsyncJobsTest >> testJobOfAnEarlierStartupHandler [
	"A startup handler that runs before AsyncJobs (a resuming start: the session forgotten) and submits a job resets the session; AsyncJobs startUp: true then must not reset it again: the job belongs to this session and ends, it is not stale"

	| job |
	self requirePlugin.
	(self probe: #noop arg: 0) wait.
	AsyncJobs forgetSession.
	job := self spin: 200000.
	AsyncJobs startUp: true.
	self deny: job state equals: #stale.
	self assert: job wait equals: { #collected. job finishedValue }.
	self assert: AsyncJobs dispatcherProcess notNil.
	self assert: (self probe: #noop arg: 0) wait equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testErrorsSession [

	self assert: AsyncJobStale new isFromEarlierSession.
	{ AsyncJobError. AsyncJobFailed. AsyncJobCancelled. AsyncJobsLimit. AsyncJobsUnavailable. VMWaitInCallback }
		do: [ :each | self deny: each new isFromEarlierSession ]
]

{ #category : 'tests' }
AsyncJobsTest >> testFail [

	| job error |
	self requirePlugin.
	job := self probe: #fail arg: 5.
	error := [ job wait. nil ]
		         on: AsyncJobFailed
		         do: [ :each | each return: each ].
	self assert: error notNil.
	self assert: error code equals: -5.
	self assert: error job identicalTo: job.
	self assert: error messageText equals: 'the probe failed with the code -5'.
	self assert: job state equals: #failed.
	self assert: job finishedValue equals: -5.
	self should: [ job result ] raise: AsyncJobFailed
]

{ #category : 'tests' }
AsyncJobsTest >> testForkedWaiterSurvivesGarbageCollection [
	"A process forked to wait for a job, which nothing else references, is reachable only through the job, which Jobs holds weakly: AsyncJobs holds the job while the process waits, so that a full garbage collection does not take both, the process gets its result and its ensure: block runs. A waiter that times out or is terminated leaves nothing held"

	| done ensured job |
	self requirePlugin.
	self idle.
	done := ensured := false.
	[ [ (AsyncJobs probe: #spin arg: 300000) wait. done := true ] ensure: [ ensured := true ] ] forkAt: Processor activePriority + 1.
	self assert: (AsyncJobs info at: #held) equals: 1.
	Smalltalk garbageCollect; garbageCollect.
	self waitUntil: [ ensured ].
	self assert: done.
	self assert: (AsyncJobs info at: #held) equals: 0.
	job := self spin: 10000000.
	self deny: (job waitTimeout: 1).
	(([ job wait ] forkAt: Processor activePriority + 1) ) terminate.
	self assert: (AsyncJobs info at: #held) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testInfo [

	| info |
	self requirePlugin.
	"the pool is configured at the first submit, wait or ensureDispatcher of the session: run alone, the test configures it"
	AsyncJobs ensureDispatcher.
	info := AsyncJobs info.
	self assert: (info at: #protocol) equals: 1.
	self assert: (info at: #version) equals: 'AsyncJobsPlugin 1.0'.
	self assert: (#( #threads #slices #wasm ) includes: (info at: #mode)).
	self assert: (info at: #threads) equals: AsyncJobs threads.
	self assert: (info at: #semaphore) > 0.
	#( #maxThreads #cpus #queued #running #finished #submitted #completed #ringHighWater #jobs #ids #delivered #held )
		do: [ :each | self assert: (info at: each) >= 0 ]
]

{ #category : 'tests' }
AsyncJobsTest >> testKeysRemovedAfterPipelinedJobs [

	| before many info |
	self requirePlugin.
	before := AsyncJobs info.
	many := (1 to: 10000) collect: [ :index | AsyncJobs probe: #noop arg: 0 ].
	many do: [ :each | self assert: each wait equals: 0 ].
	info := self idle.
	self assert: (info at: #jobs) equals: 0.
	self assert: (info at: #ids) equals: 0.
	self assert: (info at: #held) equals: 0.
	self assert: (info at: #finished) equals: 0.
	self assert: (info at: #completed) - (before at: #completed) >= 10000.
	"jobs whose results are collected: discarded at the collection"
	many := (1 to: 10000) collect: [ :index | owner probe: 0 arg: 0 ].
	many do: [ :each | self assert: each wait equals: #( #collected 0 ) ].
	info := self idle.
	self assert: (info at: #jobs) equals: 0.
	self assert: (info at: #ids) equals: 0.
	self assert: (info at: #finished) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testManyWaiters [

	| job results stray |
	self requirePlugin.
	job := self spin: 200000.
	results := OrderedCollection new.
	1 to: 8 do: [ :index | [ | answer | answer := job wait. AsyncJobs critical: [ results add: answer ] ] forkAt: Processor activePriority + 1 ].
	"a waiter that is terminated cancels nothing"
	stray := [ job wait ] forkAt: Processor activePriority + 1.
	stray terminate.
	self waitUntil: [ results size = 8 ].
	self assert: (results allSatisfy: [ :each | each == results first ]).
	self assert: job state equals: #done.
	self assert: owner collections equals: 1
]

{ #category : 'tests' }
AsyncJobsTest >> testMayWait [
	"Natively a process may always wait; mayWait: false (WebAssembly inside an FFI callback) refuses a wait"

	VMServices hasMayWaitPrimitive ifFalse: [ self assert: VMServices mayWait ].
	VMServices mayWait: false during: [
		self deny: VMServices mayWait.
		self should: [ VMServices checkMayWait ] raise: VMWaitInCallback ].
	VMServices mayWait: true during: [ VMServices checkMayWait ]
]

{ #category : 'tests' }
AsyncJobsTest >> testOrphanDiscarded [
	"A job the image collected is discarded by the dispatcher when its record comes"

	| before info |
	self requirePlugin.
	self idle.
	before := AsyncJobs info.
	owner probe: 1 arg: 100000.
	Smalltalk garbageCollect.
	self waitUntil: [ (AsyncJobs info at: #completed) > (before at: #completed) ].
	info := self idle.
	self assert: (info at: #finished) equals: 0.
	self assert: (info at: #ids) equals: 0.
	self assert: owner collections equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testDeliveredOrphanDiscarded [
	"A job whose owner collects, delivered done and then dropped without result or discard (only polled with waitTimeout:), is discarded by the dispatcher once the image collected it: after garbage collections, at a later drain (here the end of a noop probe)"

	| before |
	self requirePlugin.
	self idle.
	before := AsyncJobs info.
	1 to: 20 do: [ :i | self assert: ((owner probe: 0 arg: 0) waitTimeout: 5000) ].
	self assert: (AsyncJobs info at: #delivered) equals: 20.
	self waitUntil: [
		Smalltalk garbageCollect.
		(AsyncJobs probe: #noop arg: 0) wait.
		(AsyncJobs info at: #finished) = 0 ].
	self assert: (AsyncJobs info at: #delivered) equals: 0.
	self assert: (AsyncJobs info at: #jobs) equals: 0.
	self assert: (AsyncJobs info at: #completed) - (before at: #completed) >= 20.
	self assert: owner collections equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testDeliveredJobsUseNoFinalizationRegistry [
	"SPEC DA-11: no FinalizationRegistry. A done job whose result is to collect waits in Delivered (its id under its key) until it is collected, discarded or dropped; collecting or discarding it takes it out at once, and the VM keeps nothing"

	| registry kept job |
	self requirePlugin.
	self idle.
	registry := FinalizationRegistry default size.
	kept := (1 to: 50) collect: [ :i | owner probe: 0 arg: 0 ].
	kept do: [ :each | self assert: (each waitTimeout: 5000) ].
	self assert: FinalizationRegistry default size equals: registry.
	self assert: (AsyncJobs info at: #delivered) equals: 50.
	kept do: [ :each | self assert: each result equals: { #collected. 0 } ].
	self assert: (AsyncJobs info at: #delivered) equals: 0.
	job := owner probe: 0 arg: 0.
	self assert: (job waitTimeout: 5000).
	self assert: (AsyncJobs info at: #delivered) equals: 1.
	job discard.
	self assert: (AsyncJobs info at: #delivered) equals: 0.
	self assert: (AsyncJobs info at: #finished) equals: 0.
	self assert: (AsyncJobs info at: #jobs) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testProbeKinds [

	self requirePlugin.
	self assert: (self probe: #noop arg: 0) wait equals: 0.
	self assert: (self probe: #spin arg: 2000) wait >= 2000.
	"no sleep on WebAssembly, whose VM has no thread to block: the submit is refused"
	(AsyncJobs info at: #mode) == #wasm
		ifTrue: [ self should: [ self probe: #sleep arg: 3000 ] raise: AsyncJobError ]
		ifFalse: [ self assert: (self probe: #sleep arg: 3000) wait >= 3000 ].
	self should: [ AsyncJobs probe: #nothing arg: 0 ] raise: Error.
	self should: [ AsyncJobs probe: #spin arg: -1 ] raise: AsyncJobError.
	self assert: (AsyncJobs info at: #jobs) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testProgress [

	| job |
	self requirePlugin.
	job := self spin: 2000000.
	self waitUntil: [ job progress > 1000 ].
	self assert: job state equals: #running.
	self deny: job isDone.
	self assert: job cancel.
	self should: [ job wait ] raise: AsyncJobCancelled
]

{ #category : 'tests' }
AsyncJobsTest >> testRestartMarksStale [
	"AsyncJobs startUp: true after forgetSession, as at a resuming start: the jobs of the earlier session are stale, their waiters wake, a new semaphore is registered and a new dispatcher started"

	| job oldId oldSemaphore oldDispatcher outcome fresh |
	self requirePlugin.
	job := self spin: 10000000.
	oldId := job id.
	[
	self waitUntilRunning: job.
	oldSemaphore := AsyncJobs poolSemaphore.
	oldDispatcher := AsyncJobs dispatcherProcess.
	[ outcome := [ job wait ]
		             on: AsyncJobError
		             do: [ :error | error ] ] forkAt: Processor activePriority + 1.
	AsyncJobs forgetSession.
	AsyncJobs startUp: true.
	self waitUntil: [ outcome notNil ].
	self assert: outcome class equals: AsyncJobStale.
	self assert: outcome isFromEarlierSession.
	self assert: job state equals: #stale.
	self assert: job isDone.
	self should: [ job result ] raise: AsyncJobStale.
	self deny: job cancel.
	self assert: oldDispatcher isTerminated.
	self deny: AsyncJobs dispatcherProcess identicalTo: oldDispatcher.
	self deny: AsyncJobs poolSemaphore identicalTo: oldSemaphore.
	self assert: (Smalltalk externalObjects at: (AsyncJobs info at: #semaphore)) identicalTo: AsyncJobs poolSemaphore ] ensure: [
		"the VM of this test still has the old job: free it, as a new process would have"
		AsyncJobsPrimitives primDiscard: oldId ].
	fresh := self probe: #noop arg: 0.
	self assert: fresh wait equals: 0.
	self idle
]

{ #category : 'tests' }
AsyncJobsTest >> testSliceMode [

	| job |
	self requirePlugin.
	(AsyncJobs info at: #mode) == #wasm ifTrue: [ self skip: 'the VM runs the steps on WebAssembly' ].
	self threads: 0.
	self assert: AsyncJobs threads equals: 0.
	self assert: (AsyncJobs info at: #mode) equals: #slices.
	self assert: AsyncJobs stepperProcess notNil.
	self assert: AsyncJobs stepperProcess priority equals: Processor userBackgroundPriority.
	job := self spin: 50000.
	self assert: job wait equals: { #collected. job finishedValue }.
	self assert: (self probe: #noop arg: 0) wait equals: 0.
	AsyncJobs threads: 2.
	self assert: (AsyncJobs info at: #mode) equals: #threads.
	self assert: AsyncJobs stepperProcess isNil.
	self assert: (self probe: #noop arg: 0) wait equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testSubmitFailureForgets [

	| before |
	self requirePlugin.
	before := AsyncJobs info at: #jobs.
	self should: [ (AsyncJobs newJobFor: owner) submitWith: [ :key | Error signal: 'no submit' ] ] raise: Error.
	self assert: (AsyncJobs info at: #jobs) equals: before
]

{ #category : 'tests' }
AsyncJobsTest >> testTableFullOfDroppedJobsTakesASubmit [
	"The VM's table full of done jobs whose owner collects, which the image polled and dropped and no sweep discarded yet: a submit discards them (AsyncJobs class>>#sweepAtLimit) and goes on, instead of signalling AsyncJobsLimit"

	| made job |
	self requirePlugin.
	self idle.
	made := Array new: 65536.
	1 to: made size do: [ :i | made at: i put: (owner probe: 0 arg: 0) ].
	made do: [ :each | self assert: (each waitTimeout: 10000) ].
	self assert: (AsyncJobs info at: #finished) equals: 65536.
	made := nil.
	job := AsyncJobs probe: #noop arg: 0.
	self assert: job wait equals: 0.
	self idle
]

{ #category : 'tests' }
AsyncJobsTest >> testTableFull [
	"65,536 jobs at most, finished ones not discarded included"

	| info limit made error |
	self requirePlugin.
	info := self idle.
	self threads: 1.
	limit := 65536.
	made := OrderedCollection new: limit.
	error := [
	         limit + 1 timesRepeat: [ made add: (owner probe: 1 arg: 60000000) ].
	         nil ]
		         on: AsyncJobsLimit
		         do: [ :each | each return: each ].
	[
	self assert: error notNil.
	self assert: made size equals: limit.
	self assert: (AsyncJobs info at: #jobs) equals: limit ] ensure: [ made do: [ :each | each discard ] ].
	info := self idle.
	self assert: (info at: #jobs) equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testUnavailable [
	"Without the plugin, a submit signals AsyncJobsUnavailable and the pool has no thread"

	| setting |
	AsyncJobs isAvailable ifTrue: [ self skip: 'the VM has the AsyncJobsPlugin' ].
	setting := AsyncJobs threadsSetting.
	self should: [ AsyncJobs threads: (setting = 3 ifTrue: [ 2 ] ifFalse: [ 3 ]) ] raise: AsyncJobsUnavailable.
	self assert: AsyncJobs threadsSetting equals: setting.
	self should: [ AsyncJobs probe: #noop arg: 0 ] raise: AsyncJobsUnavailable.
	self should: [ AsyncJobs newJobFor: owner ] raise: AsyncJobsUnavailable.
	self should: [ AsyncJobs info ] raise: AsyncJobsUnavailable.
	self assert: AsyncJobs threads equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testUnloadWhileRunning [
	"Unloading the plugin cancels its jobs (value -4, ASYNC_E_CLOSING): the waiters wake, the ids are not found; the next use loads it again"

	| job outcome |
	self requirePlugin.
	job := self spin: 10000000.
	self waitUntilRunning: job.
	[ outcome := [ job wait ]
		             on: AsyncJobError
		             do: [ :error | error class ] ] forkAt: Processor activePriority + 1.
	Smalltalk vm unloadModule: 'AsyncJobsPlugin'.
	self waitUntil: [ outcome notNil ].
	self assert: outcome equals: AsyncJobCancelled.
	self assert: job state equals: #cancelled.
	self assert: job finishedValue equals: -4.
	self assert: (AsyncJobsPrimitives primState: job id into: (Array new: 2)) isNil.
	self deny: (AsyncJobsPrimitives primDiscard: job id).
	self assert: (self probe: #noop arg: 0) wait equals: 0
]

{ #category : 'tests' }
AsyncJobsTest >> testWaitInCallbackRefused [

	| job |
	self requirePlugin.
	job := self spin: 10000000.
	VMServices mayWait: false during: [
		self should: [ job wait ] raise: VMWaitInCallback.
		self deny: (job waitTimeout: 100) ].
	self assert: job cancel.
	self should: [ job wait ] raise: AsyncJobCancelled
]

{ #category : 'tests' }
AsyncJobsTest >> testWaitInDispatcherRefused [

	| job |
	self requirePlugin.
	job := self spin: 10000000.
	AsyncJobs dispatcher: Processor activeProcess during: [
		self should: [ job wait ] raise: AsyncJobError.
		self deny: (job waitTimeout: 100) ].
	self assert: job cancel.
	self should: [ job wait ] raise: AsyncJobCancelled
]

{ #category : 'tests' }
AsyncJobsTest >> testWaitTimeout [

	| job |
	self requirePlugin.
	job := self spin: 10000000.
	self deny: (job waitTimeout: 10).
	self deny: job isDone.
	self assert: job cancel.
	self assert: (job waitTimeout: 5000).
	self assert: job state equals: #cancelled.
	self should: [ job wait ] raise: AsyncJobCancelled.
	self assert: ((self probe: #noop arg: 0) waitTimeout: 5000)
]

{ #category : 'tests' }
AsyncJobsTest >> testWhenDone [

	| job ran priority |
	self requirePlugin.
	job := self spin: 50000.
	ran := OrderedCollection new.
	[ job whenDone: [ :done | ran add: done -> Processor activeProcess priority ] ] forkAt: Processor userBackgroundPriority + 1.
	job whenDone: [ ran add: #second -> Processor activeProcess priority ].
	self waitUntil: [ (AsyncJobs info at: #held) > 0 or: [ job isDone ] ].
	self waitUntil: [ ran size = 2 ].
	priority := Processor activePriority.
	self assert: (ran detect: [ :each | each key == job ]) value equals: Processor userBackgroundPriority + 1.
	self assert: (ran detect: [ :each | each key == #second ]) value equals: priority.
	self assert: (AsyncJobs info at: #held) equals: 0.
	"on a finished job, at once (in a new process)"
	job whenDone: [ ran add: #late ].
	self waitUntil: [ ran size = 3 ].
	self assert: ran last equals: #late
]
