Extension { #name : 'Date' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Pharo12to13' }
Date >> addDays: dayCount [
	"((Date year: 2018 month: 9 day: 28) addDays: 3) printString >>> '1 October 2018'"

	"Override of Pharo's method (System-Time): for a Date and a SmallInteger, DateAndTime>>#midnightAfterDaysOrNil: makes the start of the answer as DateAndTime>>#+, #asDate, Date class>>#starting: and DateAndTime>>#midnight make it, without the DateAndTime and the Durations in between; else Pharo's code below, unchanged, runs"

	self class == Date ifTrue: [
		(VMPrimitiveDateOverridesActive == true and: [ start class == DateAndTime ]) ifTrue: [
			(start midnightAfterDaysOrNil: dayCount) ifNotNil: [ :midnight |
				^ Date starting: midnight duration: (Duration days: 1) ] ] ].
	^ (self asDateAndTime + (dayCount days)) asDate
]
