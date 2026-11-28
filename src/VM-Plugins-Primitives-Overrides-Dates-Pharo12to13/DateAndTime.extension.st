Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Pharo12to13' }
DateAndTime >> - operand [
	"operand conforms to protocol DateAndTime or protocol Duration"

	"Override of Pharo's method (System-Time): for an operand of exactly Date, DateAndTime, Month, Week, Year, Schedule, Timespan, Duration, Time, SmallInteger, LargePositiveInteger, LargeNegativeInteger, SmallFloat64, BoxedFloat64, Fraction, ScaledDecimal, ByteString, WideString, ByteSymbol or WideSymbol, the answer of operand respondsTo: #asDateAndTime is known: true for a Date and a DateAndTime, tested here, and for the others what their class answers to Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime, without Behavior>>#canUnderstand:'s walk through blocks; any other class answers nil (a quick method, or one comparison for a subclass of the classes of Pharo other than Date and DateAndTime), and Pharo's code below, unchanged, runs, as when hidden"

	VMPrimitiveDateOverridesActive == true ifTrue: [
		| class |
		(((class := operand class) == Date or: [ class == DateAndTime ])
			 ifTrue: [ true ]
			 ifFalse: [ class vmPrimitiveInstancesRespondToAsDateAndTime ]) ifNotNil: [ :understands |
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
