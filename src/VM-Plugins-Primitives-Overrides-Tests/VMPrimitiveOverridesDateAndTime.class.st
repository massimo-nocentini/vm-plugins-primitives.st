"
I am a subclass of DateAndTime of a user that changes `julianDayOffset`, which `DateAndTime>>#julianDayNumber` sends, and so the calendar of `DateAndTime>>#dayMonthYearDo:`: its override computes the julian day number in place only for DateAndTimes, not for me, and `VMPrimitiveOverridesDateTest` checks that I get Pharo's answers, and that the subtractions ask me `respondsTo:`.
"
Class {
	#name : 'VMPrimitiveOverridesDateAndTime',
	#superclass : 'DateAndTime',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'accessing' }
VMPrimitiveOverridesDateAndTime >> julianDayOffset [

	^ super julianDayOffset + 1
]
