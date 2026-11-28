Extension { #name : 'Time' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Time class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"For exactly me, whether a class of its chain has a method #asDateAndTime (Time>>#asDateAndTime); nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == Time ifTrue: [ self vmPrimitiveLooksUpAsDateAndTime ]
]
