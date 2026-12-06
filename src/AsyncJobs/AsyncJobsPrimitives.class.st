"
I hold, on my class side, the primitives of the `AsyncJobsPlugin` of the VM (pharo-vm, `plugins/AsyncJobsPlugin`, protocol 1): the ones that do not depend on the kind of a job. A plugin with jobs of its own (the ZstdPlugin) has only its submit and collect primitives, and its Smalltalk side maps their failures with `signalSubmitFailure:in:`.

- `primInfo`: an Array of 13 slots (protocol, version, mode 1 threads / 2 slices / 3 WebAssembly, threads, max threads, CPUs, queued, running, finished not discarded, submitted total, completed total, semaphore index, ring high-water), or nil without the plugin;
- `primConfigureThreads:semaphoreIndex:` (-1 leaves a value as it is), `primNextFinishedInto:` (the triples clientKey, state, value of the finished jobs, written into an Array of 3 to 3,072 slots, a multiple of 3), `primState:into:` (the state; the value and the progress in the Array), `primCancel:`, `primDiscard:`, `primRunSlice:` (steps run for at most that many milliseconds on the VM thread: slice mode, `threads: 0`), `primSubmitProbe:arg:key:` (kinds 0 noop, 1 spin, 2 sleep, 3 fail: the tests and the benchmarks).

A stale or unknown id answers nil (`primState:into:`, `primCancel:`) or false (`primDiscard:`): the VM reports it as not found. Every other failure signals an `AsyncJobError` (`failed:in:`). No primitive but `primInfo` allocates in object memory.

The VM reports a missing plugin as not found too, so `AsyncJobs class>>#isAvailable` asks `primInfo` once per session, and the others are sent only when it answered.
"
Class {
	#name : 'AsyncJobsPrimitives',
	#superclass : 'Object',
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}

{ #category : 'failures' }
AsyncJobsPrimitives class >> errorNameOf: errorCode [
	"The name of a primitive's error code: the Symbol of the VM's table (Smalltalk specialObjectsArray at: 52), #operationFailed for PrimErrOperationFailed (24, beyond the table), else the code itself"

	errorCode = 24 ifTrue: [ ^ #operationFailed ].
	^ errorCode
]

{ #category : 'failures' }
AsyncJobsPrimitives class >> failed: errorCode in: primitiveName [
	"Signal the error of a failure of the primitive primitiveName of the AsyncJobsPlugin, or of a submit primitive of another plugin"

	| name |
	name := self errorNameOf: errorCode.
	name == #'resource limit exceeded' ifTrue: [
		^ AsyncJobsLimit signal: primitiveName , ': the VM holds 65,536 jobs (discard the finished ones)' ].
	name == #operationFailed ifTrue: [
		^ AsyncJobsUnavailable signal: primitiveName , ': no thread of the pool could be started' ].
	name == #'not found' ifTrue: [
		^ AsyncJobsUnavailable signal: primitiveName , ': the VM has no AsyncJobsPlugin' ].
	name == #'inappropriate operation' ifTrue: [
		^ AsyncJobError signal: primitiveName , ': the plugin is being unloaded' ].
	name == #'insufficient C memory' ifTrue: [
		^ AsyncJobError signal: primitiveName , ': insufficient C memory' ].
	^ AsyncJobError signal: primitiveName , ' failed: ' , name printString
]

{ #category : 'primitives' }
AsyncJobsPrimitives class >> primCancel: id [
	"Ask the job of id to stop: true, or false when it had finished; nil when id is stale or unknown"

	<primitive: 'primitiveCancel' module: 'AsyncJobsPlugin' error: ec>
	ec == #'not found' ifTrue: [ ^ nil ].
	^ self failed: ec in: 'primitiveCancel'
]

{ #category : 'primitives' }
AsyncJobsPrimitives class >> primConfigureThreads: threads semaphoreIndex: index [
	"Set the threads of the pool (0..64; 0: slice mode) and the index of its external semaphore; -1 leaves a value as it is. Answer the threads"

	<primitive: 'primitiveConfigure' module: 'AsyncJobsPlugin' error: ec>
	^ self failed: ec in: 'primitiveConfigure'
]

{ #category : 'primitives' }
AsyncJobsPrimitives class >> primDiscard: id [
	"Free the C side of the job of id now (cancelled first if it has not finished): true, or false when id is stale or unknown"

	<primitive: 'primitiveDiscard' module: 'AsyncJobsPlugin' error: ec>
	ec == #'not found' ifTrue: [ ^ false ].
	^ self failed: ec in: 'primitiveDiscard'
]

{ #category : 'primitives' }
AsyncJobsPrimitives class >> primInfo [
	"The pool, as an Array of 13 slots; nil when the VM has no AsyncJobsPlugin"

	<primitive: 'primitiveInfo' module: 'AsyncJobsPlugin' error: ec>
	^ nil
]

{ #category : 'primitives' }
AsyncJobsPrimitives class >> primNextFinishedInto: anArray [
	"The number n of finished jobs whose triples clientKey, state, value were written into the first 3n slots of anArray (3 to 3,072 slots, a multiple of 3)"

	<primitive: 'primitiveNextFinished' module: 'AsyncJobsPlugin' error: ec>
	^ self failed: ec in: 'primitiveNextFinished'
]

{ #category : 'primitives' }
AsyncJobsPrimitives class >> primRunSlice: milliseconds [
	"Run steps of the runnable jobs on the VM thread for at most milliseconds (0..10,000); answer the jobs left runnable. On WebAssembly 0, and nothing is run: the VM runs them between its slices"

	<primitive: 'primitiveRunSlice' module: 'AsyncJobsPlugin' error: ec>
	^ self failed: ec in: 'primitiveRunSlice'
]

{ #category : 'primitives' }
AsyncJobsPrimitives class >> primState: id into: anArray [
	"The state of the job of id (0 queued, 1 running, 2 done, 3 failed, 4 cancelled), with its value and its progress in the first two slots of anArray; nil when id is stale or unknown"

	<primitive: 'primitiveState' module: 'AsyncJobsPlugin' error: ec>
	ec == #'not found' ifTrue: [ ^ nil ].
	^ self failed: ec in: 'primitiveState'
]

{ #category : 'primitives' }
AsyncJobsPrimitives class >> primSubmitProbe: kind arg: anInteger key: clientKey [
	"Submit a probe job and answer its id: kind 0 noop, 1 spin anInteger microseconds, 2 sleep anInteger microseconds (not on WebAssembly), 3 fail with the code anInteger negated"

	<primitive: 'primitiveSubmitProbe' module: 'AsyncJobsPlugin' error: ec>
	^ self signalSubmitFailure: ec in: 'primitiveSubmitProbe'
]

{ #category : 'failures' }
AsyncJobsPrimitives class >> signalSubmitFailure: errorCode in: primitiveName [
	"Signal the error of a failed submit primitive (of this plugin or of another one): AsyncJobsLimit, AsyncJobsUnavailable, or an AsyncJobError for a bad argument, the owner being unloaded or no C memory. The submit primitive's method sends me as its fallback code (^ AsyncJobsPrimitives signalSubmitFailure: ec in: ...): when the VM's table was full of done jobs that the image dropped and the dispatcher had not swept yet (AsyncJobs class>>#sweepAtLimit discards them), I answer what that method answers when sent again with the same arguments. Nothing of this runs when the submit succeeds"

	| sender |
	((self errorNameOf: errorCode) == #'resource limit exceeded' and: [ AsyncJobs sweepAtLimit > 0 ]) ifTrue: [
		sender := thisContext sender.
		^ sender receiver perform: sender selector withArguments: sender arguments ].
	^ self failed: errorCode in: primitiveName
]
