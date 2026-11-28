Extension { #name : 'Schedule' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Schedule class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"true for exactly me: Timespan>>#asDateAndTime; nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == Schedule ifTrue: [ true ]
]
