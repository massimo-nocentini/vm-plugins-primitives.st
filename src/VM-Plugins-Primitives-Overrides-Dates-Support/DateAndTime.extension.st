Extension { #name : 'DateAndTime' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
DateAndTime class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"nil, at once, for my subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime): the subtractions of dates answer for a DateAndTime before they send this (VMPrimitiveDateOverrides class>>#respondsToAsDateAndTime:)"

	^ nil
]

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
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

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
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


{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
DateAndTime class >> midnightOfJulianDay: aJulianDayNumber offset: aDuration [
	"The DateAndTime that DateAndTime class>>#basicYear:month:day:hour:minute:second:nanoSecond:offset: makes, for any day, at midnight (local time) of the day whose julian day number it computes, aJulianDayNumber, at the offset aDuration: its seconds are 0 - aDuration asSeconds, normalized"

	^ self basicNew
		  setJdn: aJulianDayNumber
		  seconds: 0 - aDuration asSeconds
		  nano: 0
		  offset: aDuration;
		  yourself
]

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
DateAndTime class >> julianDayOfMidnightOfJulianDay: aJulianDayNumber [
	"The local julian day number of what DateAndTime>>#midnight answers for a DateAndTime whose local julian day number is aJulianDayNumber, an Integer: the julian day number that DateAndTime class>>#basicYear:month:day:hour:minute:second:nanoSecond:offset: computes from the date that DateAndTime>>#dayMonthYearDo: computes (the local julian day number of a DateAndTime made at midnight, local time, is the one it was made for, at any offset). From 1721426 to 1e9 this is aJulianDayNumber (see DateAndTime class>>#midnightOfJulianDayOrNil:offset:); out of that range it may be another day, which is computed here"

	| l n i j monthDay month fullYear p q r s |
	(aJulianDayNumber >= 1721426 and: [ aJulianDayNumber <= 1000000000 ]) ifTrue: [ ^ aJulianDayNumber ].
	"DateAndTime>>#dayMonthYearDo:"
	l := aJulianDayNumber + 68569.
	n := 4 * l // 146097.
	l := l - (146097 * n + 3 // 4).
	i := 4000 * (l + 1) // 1461001.
	l := l - (1461 * i // 4) + 31.
	j := 80 * l // 2447.
	monthDay := l - (2447 * j // 80).
	l := j // 11.
	month := j + 2 - (12 * l).
	fullYear := 100 * (n - 49) + i + l.
	"DateAndTime class>>#basicYear:month:day:hour:minute:second:nanoSecond:offset:"
	p := month - 14 quo: 12.
	q := fullYear + 4800 + p.
	r := month - 2 - (12 * p).
	s := fullYear + 4900 + p quo: 100.
	^ (1461 * q quo: 4) + (367 * r quo: 12) - (3 * s quo: 4) + (monthDay - 32075)
]

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
DateAndTime class >> julianDayOfTranslatedJulianDayOrNil: aJulianDayNumber [
	"The local julian day number of what DateAndTime>>#translateTo: answers for a DateAndTime at midnight, local time, whose local julian day number is aJulianDayNumber, an Integer: the julian day number that DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset: computes from the date that DateAndTime>>#dayMonthYearDo: computes; or nil when that date is not one it takes (a month not from 1 to 12, a day not from 1 to the days of the month), for which it signals a DateError. From 1721426 to 1e9 this is aJulianDayNumber, whose date is valid (see DateAndTime class>>#midnightOfJulianDayOrNil:offset:)"

	| l n i j monthDay month fullYear p q r s |
	(aJulianDayNumber >= 1721426 and: [ aJulianDayNumber <= 1000000000 ]) ifTrue: [ ^ aJulianDayNumber ].
	"DateAndTime>>#dayMonthYearDo:"
	l := aJulianDayNumber + 68569.
	n := 4 * l // 146097.
	l := l - (146097 * n + 3 // 4).
	i := 4000 * (l + 1) // 1461001.
	l := l - (1461 * i // 4) + 31.
	j := 80 * l // 2447.
	monthDay := l - (2447 * j // 80).
	l := j // 11.
	month := j + 2 - (12 * l).
	fullYear := 100 * (n - 49) + i + l.
	"DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset:, its checks, then its julian day number"
	(month >= 1 and: [ month <= 12 ]) ifFalse: [ ^ nil ].
	(monthDay >= 1 and: [ monthDay <= (Month daysInMonth: month forYear: fullYear) ]) ifFalse: [ ^ nil ].
	p := month - 14 quo: 12.
	q := fullYear + 4800 + p.
	r := month - 2 - (12 * p).
	s := fullYear + 4900 + p quo: 100.
	^ (1461 * q quo: 4) + (367 * r quo: 12) - (3 * s quo: 4) + (monthDay - 32075)
]

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
DateAndTime >> julianDayAfterMonthsOrNil: monthCount [
	"The local julian day number of the DateAndTime that Date class>>#year:month:day: makes in Date>>#addMonths: for a Date that starts with me, for any day and any Integer monthCount: the year, month and day of Date>>#addMonths: from the date of DateAndTime>>#dayMonthYearDo: (its algorithm, here, on my local julian day number), then the julian day number of DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset:. Or nil when I am of a subclass, my julian day number, my seconds or the seconds of my offset are not SmallIntegers, my offset is not a Duration, monthCount is not a SmallInteger, a LargePositiveInteger or a LargeNegativeInteger, my local julian day number is not a SmallInteger, or the day of the month is before 1 (for which Pharo's code signals a DateError)"

	| offsetSeconds localDay l n i j monthDay monthIndex fullYear year month day p q r s |
	(self class == DateAndTime and: [
		 julianDayNumber class == SmallInteger and: [ seconds class == SmallInteger and: [ offset class == Duration ] ] ]) ifFalse: [ ^ nil ].
	(monthCount class == SmallInteger or: [ monthCount class == LargePositiveInteger or: [ monthCount class == LargeNegativeInteger ] ])
		ifFalse: [ ^ nil ].
	"the seconds of the offset are a SmallInteger, so that the sum below signals nothing, which Pharo's code would signal at each of its four reads of the day"
	offsetSeconds := offset asSeconds.
	offsetSeconds class == SmallInteger ifFalse: [ ^ nil ].
	"DateAndTime>>#julianDayNumber, the day that DateAndTime>>#dayMonthYearDo: reads, with the floor of the quotient as //"
	localDay := julianDayNumber + (seconds + offsetSeconds // SecondsInDay).
	localDay class == SmallInteger ifFalse: [ ^ nil ].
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
	"DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset: signals a DateError for a day before 1 (month is from 1 to 12, and day is not after the end of the month), then computes the julian day number"
	day >= 1 ifFalse: [ ^ nil ].
	p := month - 14 quo: 12.
	q := year + 4800 + p.
	r := month - 2 - (12 * p).
	s := year + 4900 + p quo: 100.
	^ (1461 * q quo: 4) + (367 * r quo: 12) - (3 * s quo: 4) + (day - 32075)
]

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
DateAndTime >> midnightAfterMonthsOrNil: monthCount [
	"The start of the Date that Date>>#addMonths: of Pharo 12 answers for a Date that starts with me, for any day and any Integer monthCount: Date class>>#year:month:day: makes a DateAndTime of the local day of #julianDayAfterMonthsOrNil:, at the local offset (DateAndTime class>>#localOffset, read once the other checks passed), and Date class>>#starting: its midnight (DateAndTime>>#midnight). Or nil when #julianDayAfterMonthsOrNil: answers nil or the local offset is not a Duration of SmallInteger seconds"

	| jdn localOffset |
	jdn := (self julianDayAfterMonthsOrNil: monthCount) ifNil: [ ^ nil ].
	localOffset := DateAndTime localOffset.
	(localOffset class == Duration and: [ localOffset asSeconds class == SmallInteger ]) ifFalse: [ ^ nil ].
	^ DateAndTime midnightOfJulianDay: (DateAndTime julianDayOfMidnightOfJulianDay: jdn) offset: localOffset
]

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
DateAndTime >> midnightAfterMonthsOrNil: monthCount translatedTo: aDuration [
	"The start of the Date that Date>>#addMonths: of Pharo 13 and later answers for a Date that starts with me, at aDuration, my offset, for any day and any Integer monthCount: Date class>>#year:month:day: makes a DateAndTime of the local day of #julianDayAfterMonthsOrNil: and its midnight (Date class>>#starting:), Timespan>>#translateTo: the DateAndTime of the date of that midnight at aDuration (DateAndTime>>#translateTo:), and its midnight. Each of these DateAndTimes is at midnight, local time, so its local julian day number is the one it was made for: the local offset of the first two is not seen in the answer, and is not read. Or nil when #julianDayAfterMonthsOrNil: answers nil, aDuration is not a Duration of SmallInteger seconds, or the date that DateAndTime>>#translateTo: reads is not one that DateAndTime class>>#year:month:day:hour:minute:second:nanoSecond:offset: takes (it signals a DateError)"

	| jdn |
	jdn := (self julianDayAfterMonthsOrNil: monthCount) ifNil: [ ^ nil ].
	(aDuration class == Duration and: [ aDuration asSeconds class == SmallInteger ]) ifFalse: [ ^ nil ].
	"in the range of DateAndTime class>>#midnightOfJulianDayOrNil:offset: the three days are jdn"
	(jdn >= 1721426 and: [ jdn <= 1000000000 ]) ifTrue: [ ^ DateAndTime midnightOfJulianDay: jdn offset: aDuration ].
	"Date class>>#starting: in Date class>>#year:month:day:, DateAndTime>>#translateTo:, Date class>>#starting: in Timespan>>#translateTo:"
	jdn := DateAndTime julianDayOfMidnightOfJulianDay: jdn.
	jdn := (DateAndTime julianDayOfTranslatedJulianDayOrNil: jdn) ifNil: [ ^ nil ].
	^ DateAndTime midnightOfJulianDay: (DateAndTime julianDayOfMidnightOfJulianDay: jdn) offset: aDuration
]
