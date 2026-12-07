"
I stand for a block in a `CallbackKitRegistry` and take the values of a request as one Array (a block takes 15 arguments at most; the request of `primCallArgs: 0 ...` has 29 values).
"
Class {
	#name : 'CallbackKitTestWholeArguments',
	#superclass : 'Object',
	#instVars : [
		'block'
	],
	#category : 'CallbackKit-Tests',
	#package : 'CallbackKit-Tests'
}

{ #category : 'accessing' }
CallbackKitTestWholeArguments >> block: aBlock [

	block := aBlock
]

{ #category : 'evaluating' }
CallbackKitTestWholeArguments >> valueWithArguments: anArray [

	^ block value: anArray
]
