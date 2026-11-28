Extension { #name : 'Week' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Week class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"true for exactly me: Timespan>>#asDateAndTime; nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == Week ifTrue: [ true ]
]
