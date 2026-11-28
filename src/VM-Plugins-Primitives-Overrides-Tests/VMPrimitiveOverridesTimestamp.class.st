"
I am a class of a user that understands `asDateAndTime`, as the classes of timestamps of a library would: `VMPrimitiveOverridesDateTest` subtracts me from Dates and DateAndTimes, which then subtract my DateAndTime, and adds me to DateAndTimes, which add the proxy of a Duration that `asDuration` answers.
"
Class {
	#name : 'VMPrimitiveOverridesTimestamp',
	#superclass : 'Object',
	#instVars : [
		'dateAndTime'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'instance creation' }
VMPrimitiveOverridesTimestamp class >> on: aDateAndTime [

	^ self new setDateAndTime: aDateAndTime
]

{ #category : 'converting' }
VMPrimitiveOverridesTimestamp >> asDateAndTime [

	^ dateAndTime
]

{ #category : 'initialization' }
VMPrimitiveOverridesTimestamp >> setDateAndTime: aDateAndTime [

	dateAndTime := aDateAndTime
]

{ #category : 'converting' }
VMPrimitiveOverridesTimestamp >> asDuration [
	"Not a Duration but a proxy of one: DateAndTime>>#+ sends it #ticks, as Pharo's code does"

	^ VMPrimitiveOverridesDateProxy on: dateAndTime asDuration
]
