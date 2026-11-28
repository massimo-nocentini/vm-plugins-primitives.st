Extension { #name : 'Year' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Year class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"true for exactly me: Timespan>>#asDateAndTime; nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == Year ifTrue: [ true ]
]
