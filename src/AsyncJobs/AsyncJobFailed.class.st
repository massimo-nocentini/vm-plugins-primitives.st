"
I am signalled by `AsyncJob>>#wait` and `#result` when the job's step answered a failure: `code` is that failure (a negative SmallInteger of the plugin), and my text is the one the job's owner gives for it (`errorTextFor:`).

I am signalled in the process that waits or asks for the result, never in the dispatcher.
"
Class {
	#name : 'AsyncJobFailed',
	#superclass : 'AsyncJobError',
	#instVars : [
		'code'
	],
	#category : 'AsyncJobs',
	#package : 'AsyncJobs'
}

{ #category : 'accessing' }
AsyncJobFailed >> code [
	"The plugin's failure: a negative SmallInteger"

	^ code
]

{ #category : 'accessing' }
AsyncJobFailed >> code: anInteger [

	code := anInteger
]
