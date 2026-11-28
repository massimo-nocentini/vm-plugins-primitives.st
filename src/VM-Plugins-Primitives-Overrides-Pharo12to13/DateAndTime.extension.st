Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides-Pharo12to13' }
DateAndTime >> - operand [
	"operand conforms to protocol DateAndTime or protocol Duration"

	"Override of Pharo's method (System-Time): for a Date, a DateAndTime or a Duration, VMPrimitiveOverrides class>>#respondsToAsDateAndTime: answers what operand respondsTo: #asDateAndTime answers, without Behavior>>#canUnderstand:'s walk through blocks; for any other operand, and when hidden, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		(VMPrimitiveOverrides respondsToAsDateAndTime: operand) ifNotNil: [ :understands |
			| other |
			understands ifFalse: [ ^ self + operand negated ].
			other := operand asDateAndTime.
			^ Duration
				  seconds: SecondsInDay * (julianDayNumber - other julianDayNumberUTC) + (seconds - other secondsSinceMidnightUTC)
				  nanoSeconds: nanos - other nanoSecond ] ].
	^ (operand respondsTo: #asDateAndTime)
		ifTrue: [
			| other |
			other := operand asDateAndTime.
			Duration
				seconds: (SecondsInDay * (julianDayNumber - other julianDayNumberUTC))
							+ (seconds - other secondsSinceMidnightUTC)
				nanoSeconds: nanos - other nanoSecond ]
		ifFalse: [ self + operand negated ]
]
