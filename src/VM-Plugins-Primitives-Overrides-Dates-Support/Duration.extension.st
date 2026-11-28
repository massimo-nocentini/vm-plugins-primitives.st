Extension { #name : 'Duration' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Duration class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"For exactly me, whether a class of its chain has a method #asDateAndTime (Pharo's has not for numbers and Durations, an extension may add one); nil for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ self == Duration ifTrue: [ self vmPrimitiveLooksUpAsDateAndTime ]
]
