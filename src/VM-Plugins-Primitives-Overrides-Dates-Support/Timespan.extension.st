Extension { #name : 'Timespan' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Timespan class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"true for exactly me: Timespan>>#asDateAndTime; nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == Timespan ifTrue: [ true ]
]
