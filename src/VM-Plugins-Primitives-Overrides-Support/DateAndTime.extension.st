Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
DateAndTime class >> midnightOfJulianDayOrNil: aJulianDayNumber offset: aDuration [
	"The DateAndTime that DateAndTime class>>#basicYear:month:day:hour:minute:second:nanoSecond:offset: makes for midnight of the day aJulianDayNumber (local time) at the offset aDuration, which DateAndTime>>#midnight answers for any time of that day; or nil when aJulianDayNumber is not a SmallInteger from 1721426 (1 January of the year 1) to 1e9 (a day of the year 2733194). In that range Pharo's julian day numbers of DateAndTime>>#dayMonthYearDo: and of DateAndTime class>>#basicYear:month:day:hour:minute:second:nanoSecond:offset: are inverses, and the dates of the first are valid for the second (Year class>>#isLeapYear: counts no year 0): checked for every day of the range"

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
	"The start of (self + dayCount days) asDate, which Date>>#addDays: answers, as DateAndTime>>#+, #asDate, Date class>>#starting: and DateAndTime>>#midnight make it, at my offset; or nil when dayCount is not a SmallInteger, I am of a subclass, my offset is not a Duration, my variables or my offset's seconds are not SmallIntegers, or the day is out of the range of DateAndTime class>>#midnightOfJulianDayOrNil:offset:"

	| jdn secs nanoCount offsetSeconds |
	(self class == DateAndTime and: [ dayCount class == SmallInteger and: [ offset class == Duration ] ])
		ifFalse: [ ^ nil ].
	offsetSeconds := offset asSeconds.
	(julianDayNumber class == SmallInteger and: [
		 seconds class == SmallInteger and: [ nanos class == SmallInteger and: [ offsetSeconds class == SmallInteger ] ] ])
		ifFalse: [ ^ nil ].
	"DateAndTime>>#+ of dayCount days, whose ticks are { dayCount. 0. 0 }, then DateAndTime>>#normalizeSecondsAndNanos"
	jdn := julianDayNumber + dayCount.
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
DateAndTime >> midnightAfterMonthsOrNil: monthCount offset: aDuration [
	"The start of the Date that Date>>#addMonths: answers for a Date that starts with me, at the offset aDuration: the year, month and day of Date>>#addMonths: from my DateAndTime>>#dayMonthYearDo:, then the julian day number of DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset:, then DateAndTime class>>#midnightOfJulianDayOrNil:offset:. Or nil when monthCount is not a SmallInteger, I am of a subclass, aDuration is not a Duration of SmallInteger seconds, the day of the month is before 1, or the day is out of the range of DateAndTime class>>#midnightOfJulianDayOrNil:offset:"

	| year month day p q r s |
	(self class == DateAndTime and: [
		 monthCount class == SmallInteger and: [ aDuration class == Duration and: [ aDuration asSeconds class == SmallInteger ] ] ])
		ifFalse: [ ^ nil ].
	self dayMonthYearDo: [ :dayOfMonth :monthIndex :fullYear |
		"Date>>#addMonths:"
		year := fullYear + (monthCount + monthIndex - 1 // 12).
		month := monthIndex + monthCount - 1 \\ 12 + 1.
		day := dayOfMonth min: (Month daysInMonth: month forYear: year) ].
	"Pharo's code signals a DateError for a day before 1"
	day >= 1 ifFalse: [ ^ nil ].
	"DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset:"
	p := month - 14 quo: 12.
	q := year + 4800 + p.
	r := month - 2 - (12 * p).
	s := year + 4900 + p quo: 100.
	^ DateAndTime
		  midnightOfJulianDayOrNil: (1461 * q quo: 4) + (367 * r quo: 12) - (3 * s quo: 4) + (day - 32075)
		  offset: aDuration
]
