Extension { #name : 'Date' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Date class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"true for exactly me: Timespan>>#asDateAndTime; nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == Date ifTrue: [ true ]
]
