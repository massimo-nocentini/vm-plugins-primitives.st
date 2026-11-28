"
I am a class of a user that understands `asDateAndTime`, as the classes of timestamps of a library would: `VMPrimitiveOverridesDateTest` subtracts me from Dates and DateAndTimes, which then subtract my DateAndTime.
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
