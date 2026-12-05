"
I am the owner of the jobs that `AsyncJobsTest` submits with `AsyncJobs newJobFor:` (probe jobs of the `AsyncJobsPlugin`, whose C side is kept until their result is collected): I answer `{ #collected. job finishedValue }` and count the collections, as the Smalltalk side of a plugin with jobs of its own would collect its output.
"
Class {
	#name : 'AsyncJobsTestOwner',
	#superclass : 'Object',
	#instVars : [
		'collections'
	],
	#category : 'AsyncJobs-Tests',
	#package : 'AsyncJobs-Tests'
}

{ #category : 'owner protocol' }
AsyncJobsTestOwner >> collectAsyncJob: aJob [

	collections := self collections + 1.
	^ { #collected. aJob finishedValue }
]

{ #category : 'accessing' }
AsyncJobsTestOwner >> collections [

	^ collections ifNil: [ 0 ]
]

{ #category : 'owner protocol' }
AsyncJobsTestOwner >> errorTextFor: anInteger [

	^ 'test failure ' , anInteger printString
]

{ #category : 'jobs' }
AsyncJobsTestOwner >> probe: kindCode arg: anInteger [
	"A probe job of mine (kind 0 noop, 1 spin, 2 sleep, 3 fail), whose C side waits for its collection"

	^ (AsyncJobs newJobFor: self) submitWith: [ :key |
		  AsyncJobsPrimitives primSubmitProbe: kindCode arg: anInteger key: key ]
]
