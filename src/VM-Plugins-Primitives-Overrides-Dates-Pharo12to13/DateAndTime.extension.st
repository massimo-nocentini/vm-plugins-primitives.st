Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Pharo12to13' }
DateAndTime >> - operand [
	"operand conforms to protocol DateAndTime or protocol Duration"

	"Override of Pharo's method (System-Time): for an operand of exactly Date, DateAndTime, Month, Week, Year, Schedule, Timespan, Duration, SmallInteger, LargePositiveInteger, LargeNegativeInteger, SmallFloat64, BoxedFloat64, Fraction or ScaledDecimal, VMPrimitiveDateOverrides class>>#respondsToAsDateAndTime: answers what operand respondsTo: #asDateAndTime answers, without Behavior>>#canUnderstand:'s walk through blocks; for any other operand, and when hidden, Pharo's code below, unchanged, runs"

	VMPrimitiveDateOverrides active == true ifTrue: [
		(VMPrimitiveDateOverrides respondsToAsDateAndTime: operand) ifNotNil: [ :understands |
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
