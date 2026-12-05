"
I am signalled when the VM cannot run asynchronous jobs: it has no `AsyncJobsPlugin` (an older VM, or a VM without the core's jobs), or no thread of the pool could be started.
"
Class {
	#name : 'AsyncJobsUnavailable',
	#superclass : 'AsyncJobError',
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}

{ #category : 'accessing' }
AsyncJobsUnavailable >> messageText [

	^ messageText ifNil: [ 'the VM cannot run asynchronous jobs (no AsyncJobsPlugin)' ]
]
