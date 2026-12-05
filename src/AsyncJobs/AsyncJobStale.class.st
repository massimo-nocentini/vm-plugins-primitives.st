"
I am signalled by `AsyncJob>>#wait` and `#result` when the job was submitted in an earlier session of the image: the image was saved while the job ran (or before its result was collected) and started again, and the VM of this session has no trace of it. `AsyncJobs class>>#startUp:` wakes the processes that were waiting for such a job, which then get me.
"
Class {
	#name : 'AsyncJobStale',
	#superclass : 'AsyncJobError',
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}

{ #category : 'testing' }
AsyncJobStale >> isFromEarlierSession [

	^ true
]
