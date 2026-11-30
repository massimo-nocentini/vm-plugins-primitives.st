"
A value of a RunArray that records the comparisons sent to it, for `VMPrimitiveOverridesRunArrayTest`: `=` and `~=` add to the log of my context (an Array: the log, an OrderedCollection, then the RunArray whose cache is recorded, then optionally a trigger) the message, my tag, the argument's tag (or the argument), and that RunArray's `lastIndex`, `lastRun` and `lastOffset` at that moment. Two of us are equal when their tags are equal, so equal values need not be the same object.

A trigger is an Association, a number n -> a block: when the log reaches n entries, the trigger is removed and the block runs, within that `=` or `~=` (`~=` logs itself, then the `=` it sends).
"
Class {
	#name : 'VMPrimitiveOverridesLoggedValue',
	#superclass : 'Object',
	#instVars : [
		'tag',
		'context'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesLoggedValue class >> tag: anObject context: anArray [

	^ self new setTag: anObject context: anArray
]

{ #category : 'comparing' }
VMPrimitiveOverridesLoggedValue >> = other [

	self log: #= with: other.
	^ other class == self class and: [ tag = other tag ]
]

{ #category : 'comparing' }
VMPrimitiveOverridesLoggedValue >> hash [

	^ tag hash
]

{ #category : 'private' }
VMPrimitiveOverridesLoggedValue >> log: aSelector with: other [

	| watched |
	watched := context at: 2.
	(context at: 1) add: {
			aSelector.
			tag.
			(other class == self class
				 ifTrue: [ other tag ]
				 ifFalse: [ other ]).
			(watched ifNotNil: [ watched instVarNamed: #lastIndex ]).
			(watched ifNotNil: [ watched instVarNamed: #lastRun ]).
			(watched ifNotNil: [ watched instVarNamed: #lastOffset ]) }.
	context size >= 3 ifTrue: [
		(context at: 3) ifNotNil: [ :trigger |
			(context at: 1) size = trigger key ifTrue: [
				context at: 3 put: nil.
				trigger value value ] ] ]
]

{ #category : 'printing' }
VMPrimitiveOverridesLoggedValue >> printOn: aStream [

	aStream nextPutAll: 'v'; print: tag
]

{ #category : 'initialization' }
VMPrimitiveOverridesLoggedValue >> setTag: anObject context: anArray [

	tag := anObject.
	context := anArray
]

{ #category : 'accessing' }
VMPrimitiveOverridesLoggedValue >> tag [

	^ tag
]

{ #category : 'comparing' }
VMPrimitiveOverridesLoggedValue >> ~= other [

	self log: #'~=' with: other.
	^ super ~= other
]
