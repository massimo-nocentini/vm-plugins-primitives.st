Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Pharo12to13' }
DateAndTime >> - operand [
	"operand conforms to protocol DateAndTime or protocol Duration"

	"Override of Pharo's method (System-Time): for an operand of exactly Date, DateAndTime, Month, Week, Year, Schedule, Timespan, Duration, Time, SmallInteger, LargePositiveInteger, LargeNegativeInteger, SmallFloat64, BoxedFloat64, Fraction, ScaledDecimal, ByteString, WideString, ByteSymbol or WideSymbol, the class of the operand answers to Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime what operand respondsTo: #asDateAndTime answers, without Behavior>>#canUnderstand:'s walk through blocks; any other class answers nil at once (a quick method, or one comparison for a subclass of these), and Pharo's code below, unchanged, runs, as when hidden"

	VMPrimitiveDateOverridesActive == true ifTrue: [
		operand class vmPrimitiveInstancesRespondToAsDateAndTime ifNotNil: [ :understands |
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
