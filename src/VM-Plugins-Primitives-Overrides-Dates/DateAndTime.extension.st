Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates' }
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
	self class == DateAndTime ifTrue: [
		VMPrimitiveDateOverridesActive == true ifTrue: [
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
			^ aBlock value: monthDay value: month value: fullYear ] ].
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

{ #category : '*VM-Plugins-Primitives-Overrides-Dates' }
DateAndTime >> + operand [
	"operand conforms to protocol Duration"

	"Override of Pharo's method (System-Time): operand asDuration is sent once, as in Pharo's code; when it answers a Duration (not of a subclass), its days, seconds and nanoseconds are the ticks of Duration>>#ticks, computed without the Array; else its ticks are sent, as in Pharo's code; when hidden, Pharo's code below, unchanged, runs"

	| durationTicks |
	VMPrimitiveDateOverridesActive == true ifTrue: [
		| duration days durationSeconds |
		duration := operand asDuration.
		duration class == Duration ifFalse: [
			"Pharo's code below, on the answer of operand asDuration"
			durationTicks := duration ticks.
			^ self class basicNew
				  setJdn: julianDayNumber + durationTicks first
				  seconds: seconds + durationTicks second
				  nano: nanos + durationTicks third
				  offset: self offset;
				  yourself ].
		"Duration>>#ticks"
		durationSeconds := duration asSeconds.
		days := durationSeconds quo: SecondsInDay.
		^ self class basicNew
			  setJdn: julianDayNumber + days
			  seconds: seconds + (durationSeconds - (days * SecondsInDay))
			  nano: nanos + duration nanoSeconds
			  offset: self offset;
			  yourself ].
	durationTicks := operand asDuration ticks.
	^ self class basicNew
		setJdn: julianDayNumber + durationTicks first
			seconds: seconds + durationTicks second
			nano: nanos + durationTicks third
			offset: self offset;
		yourself
]
