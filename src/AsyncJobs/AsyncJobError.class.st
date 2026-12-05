"
I am the root of the errors of the asynchronous jobs. `job` is the `AsyncJob` concerned, when there is one.

- `AsyncJobFailed`: the job's step answered a failure (`code`, and the text of its owner's `errorTextFor:`);
- `AsyncJobCancelled`: the job was cancelled (`AsyncJob>>#cancel`, `#discard`, or its plugin was unloaded) before it finished;
- `AsyncJobStale`: the job was submitted in an earlier session of the image (the image was saved while it ran, then started again): its C side no longer exists;
- `AsyncJobsLimit`: the VM holds 65,536 jobs (finished ones that are not discarded included);
- `AsyncJobsUnavailable`: the VM has no `AsyncJobsPlugin`, or could not start a thread.

I am signalled myself for the other failures: a wait inside the dispatcher, the owner being shut down, no C memory.
"
Class {
	#name : 'AsyncJobError',
	#superclass : 'Error',
	#instVars : [
		'job'
	],
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}

{ #category : 'testing' }
AsyncJobError >> isFromEarlierSession [
	"True when the job was submitted in an earlier session of the image (AsyncJobStale)"

	^ false
]

{ #category : 'accessing' }
AsyncJobError >> job [

	^ job
]

{ #category : 'accessing' }
AsyncJobError >> job: anAsyncJob [

	job := anAsyncJob
]
