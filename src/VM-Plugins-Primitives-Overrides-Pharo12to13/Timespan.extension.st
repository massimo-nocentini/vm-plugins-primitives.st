Extension { #name : 'Timespan' }

{ #category : '*VM-Plugins-Primitives-Overrides-Pharo12to13' }
Timespan >> - operand [
	"operand conforms to protocol DateAndTime or protocol Duration"

	"Override of Pharo's method (System-Time): for a Date, a DateAndTime or a Duration, VMPrimitiveOverrides class>>#respondsToAsDateAndTime: answers what operand respondsTo: #asDateAndTime answers, without Behavior>>#canUnderstand:'s walk through blocks; for any other operand, and when hidden, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		(VMPrimitiveOverrides respondsToAsDateAndTime: operand) ifNotNil: [ :understands |
			^ understands
				  ifTrue: [ self start - operand ]
				  ifFalse: [ self + operand negated ] ] ].
	^ (operand respondsTo: #asDateAndTime)
	 	ifTrue: [ self start - operand ]
	 	ifFalse: [ self + (operand negated) ]
]
