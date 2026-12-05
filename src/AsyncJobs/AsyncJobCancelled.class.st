"
I am signalled by `AsyncJob>>#wait` and `#result` when the job was cancelled before it finished: by `AsyncJob>>#cancel` or `#discard`, or because its plugin was unloaded (`shutdownModule` cancels the jobs of its owner).
"
Class {
	#name : 'AsyncJobCancelled',
	#superclass : 'AsyncJobError',
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}
