Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
DateAndTime class >> midnightOfJulianDayOrNil: aJulianDayNumber offset: aDuration [
	"The DateAndTime that DateAndTime class>>#basicYear:month:day:hour:minute:second:nanoSecond:offset: makes for midnight of the day aJulianDayNumber (local time) at the offset aDuration, which DateAndTime>>#midnight answers for any time of that day; or nil when aJulianDayNumber is not a SmallInteger from 1721426 (1 January of the year 1) to 1e9 (27 November 2733194). In that range Pharo's julian day numbers of DateAndTime>>#dayMonthYearDo: and of DateAndTime class>>#basicYear:month:day:hour:minute:second:nanoSecond:offset: are inverses, and the dates of the first are valid for the second (Year class>>#isLeapYear: counts no year 0): checked for every day of the range"

	(aJulianDayNumber class == SmallInteger and: [ aJulianDayNumber >= 1721426 and: [ aJulianDayNumber <= 1000000000 ] ])
		ifFalse: [ ^ nil ].
	^ self basicNew
		  setJdn: aJulianDayNumber
		  seconds: 0 - aDuration asSeconds
		  nano: 0
		  offset: aDuration;
		  yourself
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
DateAndTime >> midnightAfterDaysOrNil: dayCount [
	"The start of (self + dayCount days) asDate, which Date>>#addDays: answers, as DateAndTime>>#+, #asDate, Date class>>#starting: and DateAndTime>>#midnight make it, at my offset; or nil when dayCount is not a SmallInteger, I am of a subclass, my julian day number plus dayCount is not from 1721424 to 1000000002 (two days around the range of DateAndTime class>>#midnightOfJulianDayOrNil:offset:: a first test, which a day far out of the range fails at little cost before Pharo's code runs), my offset is not a Duration, my other variables or my offset's seconds are not SmallIntegers, or the day is out of the range"

	| jdn secs nanoCount offsetSeconds |
	(self class == DateAndTime and: [ dayCount class == SmallInteger and: [ julianDayNumber class == SmallInteger ] ])
		ifFalse: [ ^ nil ].
	"DateAndTime>>#+ of dayCount days, whose ticks are { dayCount. 0. 0 }"
	jdn := julianDayNumber + dayCount.
	(jdn >= 1721424 and: [ jdn <= 1000000002 ]) ifFalse: [ ^ nil ].
	offset class == Duration ifFalse: [ ^ nil ].
	offsetSeconds := offset asSeconds.
	(seconds class == SmallInteger and: [ nanos class == SmallInteger and: [ offsetSeconds class == SmallInteger ] ])
		ifFalse: [ ^ nil ].
	"DateAndTime>>#normalizeSecondsAndNanos"
	secs := seconds.
	nanoCount := nanos.
	(NanosInSecond <= nanoCount or: [ nanoCount < 0 ]) ifTrue: [
		secs := secs + (nanoCount // NanosInSecond).
		nanoCount := nanoCount \\ NanosInSecond ].
	(SecondsInDay <= secs or: [ secs < 0 ]) ifTrue: [
		jdn := jdn + (secs // SecondsInDay).
		secs := secs \\ SecondsInDay ].
	"DateAndTime>>#julianDayNumber, the day that DateAndTime>>#midnight reads with DateAndTime>>#dayMonthYearDo:"
	^ DateAndTime midnightOfJulianDayOrNil: jdn + (secs + offsetSeconds // SecondsInDay) offset: offset
]

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
DateAndTime >> midnightAfterMonthsOrNil: monthCount offset: aDurationOrNil [
	"The start of the Date that Date>>#addMonths: answers for a Date that starts with me, at the offset aDurationOrNil, or at DateAndTime class>>#localOffset when it is nil (read only once the other checks passed): the year, month and day of Date>>#addMonths: from the day of DateAndTime>>#dayMonthYearDo: (its algorithm, here, from my local julian day number), then the julian day number of DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset:, then DateAndTime class>>#midnightOfJulianDayOrNil:offset:. Or nil when I am of a subclass, my julian day number is not a SmallInteger from 1721424 to 1000000002 (two days around the range of DateAndTime class>>#midnightOfJulianDayOrNil:offset:: a first test, which a day far out of the range fails at little cost before Pharo's code runs), monthCount is not a SmallInteger from -40000000 to 40000000 (more months than the range has: beyond, the answer is out of it), my offset is not a Duration, my seconds are not a SmallInteger, my local day is out of the range, the offset of the answer is not a Duration of SmallInteger seconds, the day of the month is before 1, or the day of the answer is out of the range"

	| localDay l n i j monthDay monthIndex fullYear year month day answerOffset p q r s |
	(self class == DateAndTime and: [
		 julianDayNumber class == SmallInteger and: [ julianDayNumber >= 1721424 and: [ julianDayNumber <= 1000000002 ] ] ])
		ifFalse: [ ^ nil ].
	(monthCount class == SmallInteger and: [
		 monthCount >= -40000000 and: [ monthCount <= 40000000 and: [ offset class == Duration and: [ seconds class == SmallInteger ] ] ] ])
		ifFalse: [ ^ nil ].
	"DateAndTime>>#julianDayNumber, the day that DateAndTime>>#dayMonthYearDo: reads, with the floor of the quotient as //"
	localDay := julianDayNumber + (seconds + offset asSeconds // SecondsInDay).
	(localDay class == SmallInteger and: [ localDay >= 1721426 and: [ localDay <= 1000000000 ] ]) ifFalse: [ ^ nil ].
	"DateAndTime>>#dayMonthYearDo:"
	l := localDay + 68569.
	n := 4 * l // 146097.
	l := l - (146097 * n + 3 // 4).
	i := 4000 * (l + 1) // 1461001.
	l := l - (1461 * i // 4) + 31.
	j := 80 * l // 2447.
	monthDay := l - (2447 * j // 80).
	l := j // 11.
	monthIndex := j + 2 - (12 * l).
	fullYear := 100 * (n - 49) + i + l.
	"Date>>#addMonths:"
	year := fullYear + (monthCount + monthIndex - 1 // 12).
	month := monthIndex + monthCount - 1 \\ 12 + 1.
	day := monthDay min: (Month daysInMonth: month forYear: year).
	"Pharo's code signals a DateError for a day before 1"
	day >= 1 ifFalse: [ ^ nil ].
	answerOffset := aDurationOrNil ifNil: [ DateAndTime localOffset ].
	(answerOffset class == Duration and: [ answerOffset asSeconds class == SmallInteger ]) ifFalse: [ ^ nil ].
	"DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset:"
	p := month - 14 quo: 12.
	q := year + 4800 + p.
	r := month - 2 - (12 * p).
	s := year + 4900 + p quo: 100.
	^ DateAndTime
		  midnightOfJulianDayOrNil: (1461 * q quo: 4) + (367 * r quo: 12) - (3 * s quo: 4) + (day - 32075)
		  offset: answerOffset
]
