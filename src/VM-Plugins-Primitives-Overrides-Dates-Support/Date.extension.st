Extension { #name : 'Date' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Date class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"nil, at once, for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime), in place of the method of Timespan class: the subtractions of dates answer for a Date before they send this (VMPrimitiveDateOverrides class>>#respondsToAsDateAndTime:)"

	^ nil
]
