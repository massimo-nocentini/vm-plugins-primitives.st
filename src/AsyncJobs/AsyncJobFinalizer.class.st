"
I discard the C side of a finished `AsyncJob` when the image collects the job before anyone collected its result or discarded it (`FinalizationRegistry default` sends me `finalize`): the backstop of the jobs that were delivered done and then dropped, such as a job only polled with `isDone` or `waitTimeout:`, or one whose `whenDone:` blocks never asked for its result. Without me such a job kept its plugin-owned result and one of the VM's 65,536 slots for the rest of the session. A job that is collected before its record arrives is discarded by the dispatcher instead (`AsyncJobs class>>#finished:state:value:`).

I hold only the job's id and the token of its session, never the job. The job keeps me and sends me `forget` when its C side is discarded (`result`, `discard`): I stay registered until the job is collected, and then do nothing. I discard nothing after an image restart (the VM has no trace of the id), nor without the plugin, and at most once; an id that the VM no longer knows (discarded meanwhile) is answered as not found.
"
Class {
	#name : 'AsyncJobFinalizer',
	#superclass : 'Object',
	#instVars : [
		'id',
		'session'
	],
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}

{ #category : 'instance creation' }
AsyncJobFinalizer class >> id: anInteger session: aSession [

	^ self new setId: anInteger session: aSession
]

{ #category : 'finalization' }
AsyncJobFinalizer >> finalize [
	"Discard the job's C side, once, when it belongs to this session and the plugin is there"

	| discarding |
	discarding := id.
	id := nil.
	discarding ifNil: [ ^ self ].
	(session == AsyncJobs session and: [ AsyncJobs isAvailable ]) ifFalse: [ ^ self ].
	[ AsyncJobsPrimitives primDiscard: discarding ]
		on: AsyncJobError
		do: [ :error | error return: nil ]
]

{ #category : 'finalization' }
AsyncJobFinalizer >> forget [
	"The job's C side was discarded (its result collected, or discard): do nothing when it is collected"

	id := nil
]

{ #category : 'accessing' }
AsyncJobFinalizer >> id [

	^ id
]

{ #category : 'initialization' }
AsyncJobFinalizer >> setId: anInteger session: aSession [

	id := anInteger.
	session := aSession
]
