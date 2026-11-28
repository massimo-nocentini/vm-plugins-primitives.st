Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
DateAndTime >> julianDayOffset [
	"Return the offset in julian days possibly introduced by the timezone offset"

	"Override of Pharo's method (System-Time): the floor of a quotient by an Integer is // (Number>>#//, and the primitives of SmallInteger and LargeInteger), without the Fraction that / makes for most times of the day; when hidden, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [ ^ seconds + self offset asSeconds // SecondsInDay ].
	^ ((seconds + self offset asSeconds) / SecondsInDay) floor
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
DateAndTime >> dayMonthYearDo: aBlock [
	"Return the value of executing block with the Gregorian Calender day, month and year as arguments,
	as computed from my Julian Day Number, julianDayNumber.
	See http://en.wikipedia.org/wiki/Julian_date#Gregorian_calendar_from_Julian_day_number

    A short Description for the Constants used below:
    - 400 years span 146097 days in gregorian calendar.
    - 100 years span 36524 days, except every 400 years.
    - 4 years span 1461 days, except every 100 years.
    - 1 year spans 365 days, except every four years
    "

	"Override of Pharo's method (System-Time): for a DateAndTime, not of a subclass, the code below with the julian day number of DateAndTime>>#julianDayNumber and #julianDayOffset computed in place, the floor of the quotient as //; else, and when hidden, Pharo's code below, unchanged, runs"

	| l n i j monthDay month fullYear |
	(self class == DateAndTime and: [ VMPrimitiveOverrides hidden not ]) ifTrue: [
		"DateAndTime>>#julianDayNumber and #julianDayOffset, with the floor of the quotient as //"
		l := julianDayNumber + (seconds + offset asSeconds // SecondsInDay) + 68569.
		n := 4 * l // 146097.
		l := l - (146097 * n + 3 // 4).
		i := 4000 * (l + 1) // 1461001.
		l := l - (1461 * i // 4) + 31.
		j := 80 * l // 2447.
		monthDay := l - (2447 * j // 80).
		l := j // 11.
		month := j + 2 - (12 * l).
		fullYear := 100 * (n - 49) + i + l.
		^ aBlock value: monthDay value: month value: fullYear ].
	l := self julianDayNumber + 68569.
	n := 4 * l // 146097.
	l := l - (146097 * n + 3 // 4).
	i := 4000 * (l + 1) // 1461001.
	l := l - (1461 * i // 4) + 31.
	j := 80 * l // 2447.
	monthDay := l - (2447 * j // 80).
	l := j // 11.
	month := j + 2 - (12 * l).
	fullYear := 100 * (n - 49) + i + l.

	^ aBlock
		value: monthDay
		value: month
		value: fullYear
]

{ #category : '*VM-Plugins-Primitives-Overrides' }
DateAndTime >> + operand [
	"operand conforms to protocol Duration"

	"Override of Pharo's method (System-Time): for a Duration, its days, seconds and nanoseconds are the ticks of Duration>>#ticks, without the Array; else Pharo's code below, unchanged, runs"

	| durationTicks |
	VMPrimitiveOverrides hidden ifFalse: [
		operand class == Duration ifTrue: [
			| days durationSeconds |
			durationSeconds := operand asSeconds.
			days := durationSeconds quo: SecondsInDay.
			^ self class basicNew
				  setJdn: julianDayNumber + days
				  seconds: seconds + (durationSeconds - (days * SecondsInDay))
				  nano: nanos + operand nanoSeconds
				  offset: self offset;
				  yourself ] ].
	durationTicks := operand asDuration ticks.
	^ self class basicNew
		setJdn: julianDayNumber + durationTicks first
			seconds: seconds + durationTicks second
			nano: nanos + durationTicks third
			offset: self offset;
		yourself
]
