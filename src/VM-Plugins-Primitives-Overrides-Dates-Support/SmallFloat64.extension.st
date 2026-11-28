Extension { #name : 'SmallFloat64' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
SmallFloat64 class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"For exactly me, whether a class of its chain has a method #asDateAndTime (Pharo's has not for numbers and Durations, an extension may add one); nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == SmallFloat64 ifTrue: [ self vmPrimitiveLooksUpAsDateAndTime ]
]
