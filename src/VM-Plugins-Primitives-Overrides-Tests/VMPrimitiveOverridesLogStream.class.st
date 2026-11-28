"
I am a ReadStream that keeps the list of the messages a matcher sends me (`next`, `peek`, `atEnd`, `position`, `position:`, `skip:`, `back`, `upToEnd`), with their arguments, in `log`. `VMPrimitiveOverridesRegexTest` compares the logs of the overrides with those of Pharo's code.
"
Class {
	#name : 'VMPrimitiveOverridesLogStream',
	#superclass : 'ReadStream',
	#instVars : [
		'log'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'testing' }
VMPrimitiveOverridesLogStream >> atEnd [

	self log add: #atEnd.
	^ super atEnd
]

{ #category : 'positioning' }
VMPrimitiveOverridesLogStream >> back [

	self log add: #back.
	^ super back
]

{ #category : 'accessing' }
VMPrimitiveOverridesLogStream >> log [
	"The messages sent to me, in order: a Symbol, or an Association of the Symbol and the argument"

	^ log ifNil: [ log := OrderedCollection new ]
]

{ #category : 'accessing' }
VMPrimitiveOverridesLogStream >> next [

	self log add: #next.
	^ super next
]

{ #category : 'accessing' }
VMPrimitiveOverridesLogStream >> peek [

	self log add: #peek.
	^ super peek
]

{ #category : 'positioning' }
VMPrimitiveOverridesLogStream >> position [

	self log add: #position.
	^ super position
]

{ #category : 'positioning' }
VMPrimitiveOverridesLogStream >> position: anInteger [

	self log add: #position: -> anInteger.
	^ super position: anInteger
]

{ #category : 'positioning' }
VMPrimitiveOverridesLogStream >> skip: anInteger [

	self log add: #skip: -> anInteger.
	^ super skip: anInteger
]

{ #category : 'accessing' }
VMPrimitiveOverridesLogStream >> upToEnd [

	self log add: #upToEnd.
	^ super upToEnd
]
