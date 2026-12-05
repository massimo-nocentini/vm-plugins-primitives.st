"
I am signalled by a submit when the VM already holds its maximum of 65,536 jobs: those queued, running, and finished but not yet discarded. A job is discarded when its result is collected (`AsyncJob>>#result`, `#wait`), by `AsyncJob>>#discard`, at its end when nothing is to be collected (failed, cancelled, or a probe), or by the dispatcher when the image collected its `AsyncJob`.
"
Class {
	#name : 'AsyncJobsLimit',
	#superclass : 'AsyncJobError',
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}
