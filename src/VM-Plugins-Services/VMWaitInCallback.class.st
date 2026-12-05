"
I am signalled when a process would block, waiting for the VM to finish some work, while the VM cannot do that work: on WebAssembly, inside an FFI callback (`VMServices class>>#mayWait` answers false). The VM runs the steps of the asynchronous jobs (and the host answers the fetches) only between its slices, and no slice ends while a callback runs, so such a wait would never end.

The answer of `mayWait` is global to the VM: while any callback runs, every process is refused, not only the one in the callback. Natively nothing signals me: a process may wait anywhere, inside a callback too.

`AsyncJob>>#wait` signals me (package `AsyncJobs`). `WebFetchInCallback` of web-fetch.st is the same refusal for the fetches, kept apart in this version.
"
Class {
	#name : 'VMWaitInCallback',
	#superclass : 'Error',
	#category : 'VM-Plugins-Services',
	#package : 'VM-Plugins-Services'
}

{ #category : 'testing' }
VMWaitInCallback >> isFromEarlierSession [
	"False: I am about this session's callbacks, not about a handle of an earlier session"

	^ false
]

{ #category : 'accessing' }
VMWaitInCallback >> messageText [

	^ messageText ifNil: [ 'a wait inside an FFI callback, where the VM runs no job and answers no request until the callback returns' ]
]
