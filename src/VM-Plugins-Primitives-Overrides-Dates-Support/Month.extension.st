Extension { #name : 'Month' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Month class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"true for exactly me: Timespan>>#asDateAndTime; nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == Month ifTrue: [ true ]
]
