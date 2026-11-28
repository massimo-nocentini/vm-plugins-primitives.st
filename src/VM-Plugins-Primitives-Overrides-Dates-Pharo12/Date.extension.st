Extension { #name : 'Date' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Pharo12' }
Date >> addMonths: monthCount [
	"((Date year: 2018 month: 9 day: 28) addMonths: 3) printString>>> '28 December 2018'"

	"Override of Pharo's method (System-Time): for a Date (not of a subclass) and an Integer, DateAndTime>>#midnightAfterMonthsOrNil: makes the start of the answer, at the local offset (read once its checks pass), as Date class>>#year:month:day: makes it, from the algorithm of DateAndTime>>#dayMonthYearDo: run once on the receiver's day, where Pharo's code takes four, for any day; else, and when hidden, Pharo's code below, unchanged, runs"

	|year month maxDaysInMonth day |
	self class == Date ifTrue: [
		(VMPrimitiveDateOverridesActive == true and: [ start class == DateAndTime ]) ifTrue: [
			(start midnightAfterMonthsOrNil: monthCount) ifNotNil: [ :midnight |
				^ Date starting: midnight duration: (Duration days: 1) ] ] ].
	year := self year + (monthCount + self monthIndex - 1 // 12).
	month := self monthIndex + monthCount - 1 \\ 12 + 1.
	maxDaysInMonth := Month daysInMonth: month forYear: year.
	day := self dayOfMonth min: maxDaysInMonth.
	^ Date year: year month: month day: day
]
